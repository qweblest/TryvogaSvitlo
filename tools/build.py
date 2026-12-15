"""Packager for KDE and Windows. Python 3.9+ standard library."""

import json
import re
import struct
import sys
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
KDE = ROOT / "kde"
OUT = ROOT / "dist"
VERSION = json.loads((KDE / "metadata.json").read_text(encoding="utf-8"))["KPlugin"]["Version"]


def read_js(file, name):
    source = (KDE / "contents/ui" / file).read_text(encoding="utf-8")
    pos = re.search(r"^var " + re.escape(name) + r" = ", source, re.MULTILINE).end()
    return json.JSONDecoder().raw_decode(source, pos)[0]


def assets():
    data = {
        name: read_js("Geometry.js", name)
        for name in ("width", "height", "districts", "outlines", "labels")
    }
    regions = read_js("Regions.js", "districts")
    ids = read_js("HistoryIds.js", "ids")
    data.update(regions=regions, names=list(regions), ids=ids)
    if len(regions) != 27 or sum(map(len, regions.values())) != 126:
        raise ValueError("Update the coverage tests when the region list changes")
    if len(ids) != len(set(ids.values())) or any(not i.isdigit() for i in ids.values()):
        raise ValueError("History ID collision")
    return data


def icon(name, rgb):
    """Small multi-resolution BMP-format ICO resources with the same shield as Plasma."""

    def segment(x, y, a, b, c, d):
        dx, dy = c - a, d - b
        t = max(0, min(1, ((x - a) * dx + (y - b) * dy) / (dx * dx + dy * dy)))
        return (x - a - t * dx) ** 2 + (y - b - t * dy) ** 2 < 2.9

    def pixel(x, y):
        dist = abs(x - 16)
        if dist > 13 or y < 1 + 0.38 * dist or y > 31 - 0.51 * dist - 0.059 * dist * dist:
            return bytes(4)
        if name == "Clear":
            mark = segment(x, y, 9, 16, 14, 21) or segment(x, y, 14, 21, 23, 10)
        elif name == "Active":
            mark = segment(x, y, 16, 8, 16, 16) or (x - 16) ** 2 + (y - 22) ** 2 < 4.5
        elif name == "Unknown":
            mark = (
                9 < (x - 16) ** 2 + (y - 11) ** 2 < 34
                and (y < 11 or x > 16)
                or segment(x, y, 19, 14, 16, 17)
                or (x - 16) ** 2 + (y - 22) ** 2 < 4.5
            )
        else:
            mark = segment(x, y, 16, 9, 16, 21) or segment(x, y, 10, 15, 22, 15)
        r, g, b = (12, 28, 43) if mark else rgb
        return bytes((b, g, r, 255))

    sizes = (16, 24, 32, 48, 64)
    header = struct.pack("<HHH", 0, 1, len(sizes))
    body = b""
    for n in sizes:
        pixels = [
            pixel((x + 0.5) * 32 / n, (y + 0.5) * 32 / n)
            for y in reversed(range(n))
            for x in range(n)
        ]
        mask = bytearray(((n + 31) // 32) * 4 * n)
        for idx, p in enumerate(pixels):
            if not p[-1]:
                y, x = divmod(idx, n)
                mask[y * ((n + 31) // 32) * 4 + x // 8] |= 128 >> (x % 8)
        bmp = (
            struct.pack("<IiiHHIIiiII", 40, n, n * 2, 1, 32, 0, n * n * 4, 0, 0, 0, 0)
            + b"".join(pixels)
            + mask
        )
        header += struct.pack(
            "<BBBBHHII", n, n, 0, 0, 1, 32, len(bmp), 6 + 16 * len(sizes) + len(body)
        )
        body += bmp
    return header + body


def archive(dest, pairs):
    with ZipFile(dest, "w") as z:
        for filename, file in sorted(pairs):
            info = ZipInfo(filename, (2026, 1, 1, 0, 0, 0))
            info.external_attr = 0o100644 << 16
            z.writestr(info, file.read_bytes(), compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(dest) as z:
        if z.testzip() is not None:
            raise OSError("Archive verification failed")
    print(dest.name, dest.stat().st_size, "bytes")


def source_files(folder):
    for path in folder.rglob("*"):
        rel = path.relative_to(folder)
        if not path.is_file() or path.is_symlink():
            continue
        if set(rel.parts).intersection(
            {".git", "__pycache__", ".idea", ".vs", ".vscode", "dist", "bin", "obj", ".venv"}
        ):
            continue
        if path.name in {"LICENSE", ".gitignore", ".gitattributes"} or path.suffix.lower() in {
            ".cs",
            ".qml",
            ".js",
            ".md",
            ".txt",
            ".png",
            ".wav",
            ".py",
            ".json",
            ".xml",
            ".yml",
            ".yaml",
        }:
            yield rel.as_posix(), path


def desktop():
    from portable import prepare
    return prepare(ROOT, OUT, icon)


def windows(test=False):
    from portable import build
    build(ROOT, OUT, VERSION, desktop(), test)


def main():
    OUT.mkdir(exist_ok=True)
    targets = sys.argv[1:] or ["kde", "windows", "source"]
    for target in targets:
        if target == "kde":
            assets()
            archive(OUT / ("tryvoha-" + VERSION + ".plasmoid"), source_files(KDE))
        elif target == "desktop":
            desktop()
        elif target == "windows":
            windows()
        elif target == "test-windows":
            windows(True)
        elif target == "source":
            allowed = {
                "kde",
                "tests",
                "tools",
                "docs",
                "windows",
                ".github",
                "README.md",
                "LICENSE",
                "MAP-LICENSE.txt",
                "CHANGELOG.md",
                ".gitignore",
                ".gitattributes",
            }
            archive(
                OUT / ("Tryvoha-Source-" + VERSION + ".zip"),
                [
                    ("Tryvoha/" + name, p)
                    for name, p in source_files(ROOT)
                    if name.split("/")[0] in allowed
                ],
            )
        else:
            raise SystemExit("Use kde, desktop, windows, test-windows or source")


if __name__ == "__main__":
    main()
