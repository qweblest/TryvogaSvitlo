"""Check an explicitly configured public GitHub repository and install a pinned release."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time
from urllib.parse import urlsplit
from urllib.request import build_opener, HTTPRedirectHandler, Request
from zipfile import ZipFile

HERE = Path(__file__).resolve().parent
WIN = (HERE / "Desktop.qml").is_file()
REPO = r"[a-zA-Z0-9][a-zA-Z0-9-]{0,38}/[a-zA-Z0-9_][a-zA-Z0-9_.-]{0,99}"
DIGEST = r"[0-9a-f]{64}"
APP_ID = "ua.airwatch.plasma"
HOSTS = {"github.com", "api.github.com", "release-assets.githubusercontent.com",
         "objects.githubusercontent.com", "github-releases.githubusercontent.com"}


def version(value):
    if not isinstance(value, str) or not re.fullmatch(r"(?:0|[1-9]\d{0,6})(?:\.(?:0|[1-9]\d{0,6})){2}", value, re.ASCII):
        raise ValueError("Invalid version")
    return tuple(map(int, value.split(".")))


def asset_name(tag, windows):
    return "Tryvoha-Windows-" + tag + ".zip" if windows else "tryvoha-" + tag + ".plasmoid"


def validate_url(url):
    u = urlsplit(url)
    if u.scheme != "https" or u.netloc not in HOSTS:
        raise ValueError("Invalid release host")
    return url


class GithubRedirect(HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return super().redirect_request(req, fp, code, msg, headers, validate_url(newurl))


def fetch(url, limit, sink=None):
    req = Request(validate_url(url), headers={"User-Agent": "Tryvoha-Updater/1"})
    deadline = time.monotonic() + (360 if sink else 18)
    digest = hashlib.sha256()
    buf = bytearray()
    with build_opener(GithubRedirect()).open(req, timeout=15) as response:
        validate_url(response.geturl())
        if response.status != 200:
            raise ValueError("HTTP error")
        while True:
            chunk = response.read(256 * 1024)
            if not chunk:
                break
            limit -= len(chunk)
            if limit < 0 or time.monotonic() > deadline:
                raise ValueError("Too large or timed out")
            if sink is None:
                buf.extend(chunk)
            else:
                sink.write(chunk)
                digest.update(chunk)
    return digest.hexdigest() if sink else json.loads(buf)


def select(release, current, windows):
    tag = release.get("tag_name", "")
    if release.get("draft") or release.get("prerelease") or not tag.startswith("v"):
        return {"state": "current"}
    new = tag[1:]
    if version(new) <= version(current):
        return {"state": "current"}
    name = asset_name(new, windows)
    assets = [a for a in release["assets"] if a.get("name") == name and a.get("state") == "uploaded"]
    if len(assets) != 1:
        raise ValueError("Missing platform asset")
    sha = assets[0].get("digest") or ""
    if not re.fullmatch("sha256:" + DIGEST, sha):
        raise ValueError("Missing SHA-256")
    return {"state": "available", "version": new, "sha": sha[7:]}


def verify_zip(bundle, repo, new, windows):
    limit = (1200 if windows else 16) * 1024 * 1024
    files = set()
    for entry in bundle.infolist():
        path = entry.filename
        pieces = path.split("/")
        limit -= entry.file_size
        if (limit < 0 or len(files) >= 16000 or not path or "\\" in path or ":" in path
                or any(p in ("", ".", "..") or p.endswith((".", " ")) for p in pieces)
                or path.casefold() in files or stat.S_ISLNK(entry.external_attr >> 16)
                or (windows and any(re.fullmatch(r"(CON|AUX|NUL|PRN|COM\d|LPT\d)(\..*)?", p, re.I) for p in pieces))):
            raise ValueError("Invalid archive path or size")
        files.add(path.casefold())
    meta_path = "app/metadata.json" if windows else "metadata.json"
    if bundle.getinfo(meta_path).file_size > 32768:
        raise ValueError("Oversized metadata")
    meta = json.loads(bundle.read(meta_path))
    if (meta["KPlugin"]["Id"] != APP_ID or meta["KPlugin"]["Version"] != new
            or meta["X-Tryvoha-Repository"] != repo):
        raise ValueError("Wrong release")
    required = ("Tryvoha.exe", "runtime/pythonw.exe", "app/desktop.py", "app/updates.py",
                "runtime/PySide6/Qt6WebEngineCore.dll", "app/Desktop.qml") if windows else (
                "contents/ui/main.qml", "contents/code/updates.py")
    for name in required:
        if not bundle.getinfo(name).file_size:
            raise ValueError("Missing file")


def install(repo, current, new, digest, windows):
    if not re.fullmatch(REPO, repo) or version(new) <= version(current) or not re.fullmatch(DIGEST, digest):
        raise ValueError("Invalid update request")
    # The digest comes from the offer shown to the user. Recheck the latest
    # release in case it was withdrawn or replaced before confirmation.
    offer = select(fetch(f"https://api.github.com/repos/{repo}/releases/latest", 2_000_000), current, windows)
    if offer.get("sha") != digest or offer.get("version") != new:
        raise ValueError("Release changed")
    name = asset_name(new, windows)
    url = f"https://github.com/{repo}/releases/download/v{new}/{name}"
    with tempfile.TemporaryDirectory(prefix="tryvoha-") as temp:
        archive = Path(temp) / name
        with archive.open("wb") as file:
            actual = fetch(url, (350 if windows else 8) * 1024 * 1024, file)
        if actual != digest:
            raise ValueError("Digest mismatch")
        with ZipFile(archive) as bundle:
            verify_zip(bundle, repo, new, windows)
            if windows:
                root = HERE.parent
                if sys.platform != "win32" or HERE.name != "app" or not (root / "Tryvoha.exe").is_file():
                    raise ValueError("Not a portable installation")
                stage = Path(tempfile.mkdtemp(prefix=".tryvoha-", dir=root))
                try:
                    bundle.extractall(stage / "new")
                    shutil.copyfile(root / "Tryvoha.exe", stage / "Apply.exe")
                    return {"state":"prepared", "folder":stage.name}
                except Exception:
                    shutil.rmtree(stage, ignore_errors=True)
                    raise
            if bundle.testzip():
                raise ValueError("Corrupt archive")
        subprocess.run(["kpackagetool6", "-t", "Plasma/Applet", "-u", str(archive)],
                       check=True, capture_output=True, timeout=90)
        return {"state":"installed", "version":new}


def run(args):
    meta = json.loads((HERE / "metadata.json" if WIN else HERE.parents[1] / "metadata.json").read_bytes())
    repo = meta.get("X-Tryvoha-Repository", "")
    current = meta["KPlugin"]["Version"]
    version(current)
    if not repo:
        return {"state":"local", "current":current}
    if not re.fullmatch(REPO, repo):
        raise ValueError("Invalid repository")
    if args == ["check"]:
        data = fetch(f"https://api.github.com/repos/{repo}/releases/latest", 2_000_000)
        return dict(select(data, current, WIN), current=current)
    if len(args) == 3 and args[0] == "install":
        return install(repo, current, args[1], args[2], WIN)
    raise ValueError("Invalid action")


if __name__ == "__main__":
    try:
        print(json.dumps(run(sys.argv[1:])))
    except Exception:
        print(json.dumps({"state":"error"}))
