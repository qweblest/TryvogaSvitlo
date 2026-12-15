"""Generate a desktop app from the Plasma UI. Package a pinned Windows x64 runtime."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import urllib.request
from zipfile import ZipFile, ZIP_DEFLATED, ZipInfo


def prepare(root, out, icon):
    app = out / "desktop"
    app.mkdir(exist_ok=True)
    substitutions = {
        "import org.kde.kirigami as Kirigami\n": "",
        "import org.kde.plasma.plasmoid\n": "",
        "Kirigami.Units.gridUnit": "18",
        "Kirigami.Units.smallSpacing": "4",
        '"ua.airwatch.plasma-" + Plasmoid.id': '"TryvohaMap"',
        'application === "plasmashell"': 'application === "Tryvoha"',
        "KDE не прийняло сповіщення.": "Windows не прийняла сповіщення.",
        "Мапа подій працює в оболонці Plasma. Додайте віджет на панель KDE.": "Запустіть Tryvoha.exe.",
        "У Kali встановіть модуль і повторно увійдіть у сеанс Plasma.": "Розпакуйте архів повністю.",
        "sudo apt install qml6-module-qtwebengine": "runtime/PySide6/QtWebEngineProcess.exe",
    }
    for src in (root / "kde/contents/ui").iterdir():
        if src.name in ("main.qml", "Notifier.qml", "AudioCue.qml", "UpdateTransport.qml") or src.suffix not in (".js", ".qml"):
            continue
        text = src.read_text(encoding="utf-8")
        for before, after in substitutions.items():
            text = text.replace(before, after)
        if any(s in text for s in ("Kirigami.", "org.kde.", "Plasmoid.")):
            raise ValueError("Unmapped platform-specific API in " + src.name)
        (app / src.name).write_text(text, encoding="utf-8")
    for name in ["Desktop.qml", "Notifier.qml", "desktop.py", "startup.py", "UpdateTransport.qml"]:
        shutil.copyfile(root / "windows" / name, app / name)
    shutil.copyfile(root / "kde/metadata.json", app / "metadata.json")
    shutil.copyfile(root / "kde/contents/code/updates.py", app / "updates.py")
    shutil.copytree(root / "kde/contents/ui/sounds", app / "sounds", dirs_exist_ok=True)
    for name, rgb in {"Setup":(101,172,250), "Active":(255,83,102),
                      "Clear":(36,201,152), "Unknown":(248,180,73)}.items():
        (app / (name + ".ico")).write_bytes(icon(name, rgb))
    return app


def compile_launcher(win, out, app):
    exe = out / "Tryvoha.exe"
    if os.name == "nt":
        base = Path(os.environ["WINDIR"]) / "Microsoft.NET"
        csc = base / "Framework64/v4.0.30319/csc.exe"
        compiler = [str(csc), "-nologo", "-codepage:65001", "-lib:" + str(csc.parent)]
    else:
        compiler = [os.environ.get("MCS", "mcs")]
    subprocess.run(compiler + ["-target:winexe", "-platform:x64", "-optimize+",
                              "-r:System.dll", "-r:System.Windows.Forms.dll",
                              "-out:" + str(exe), "-win32icon:" + str(app / "Setup.ico"),
                              str(win / "Launch.cs")], check=True)
    return exe


def dependencies(win, out):
    cache = Path(os.getenv("TRYVOHA_DEPS", out / "downloads"))
    cache.mkdir(parents=True, exist_ok=True)
    for url, expected in json.loads((win / "deps.json").read_text(encoding="utf-8")):
        f = cache / url.rsplit("/", 1)[-1]
        temp = f.with_suffix(".part")
        src = f
        if not f.is_file():
            print("Downloading", f.name, flush=True)
            with urllib.request.urlopen(url, timeout=120) as incoming, temp.open("wb") as dest:
                shutil.copyfileobj(incoming, dest)
            src = temp
        digest = hashlib.sha256()
        with src.open("rb") as stream:
            for chunk in iter(lambda: stream.read(1024 * 1024), b""):
                digest.update(chunk)
        if digest.hexdigest() != expected:
            raise ValueError("SHA-256 mismatch: " + str(src))
        if src == temp:
            temp.replace(f)
        yield f


def needed(path):
    if ".dist-info/" in path:
        return True
    if path.endswith((".pyi", ".lib", ".qmltypes", ".pdb", ".debug.pak", ".debug.bin")):
        return False
    if not path.startswith("PySide6/"):
        return not path.startswith("shiboken6/include/")
    rel = path[8:]
    if rel.startswith("plugins/"):
        return rel.split("/")[1] in {
            "platforms", "imageformats", "iconengines", "styles",
            "tls", "networkinformation"}
    if rel.startswith("translations/"):
        return rel.startswith(("translations/qtwebengine_locales/", "translations/qtbase_uk"))
    if rel.startswith(("avcodec-", "avformat-", "avutil-", "swresample-", "swscale-", "qml/Qt/labs/", "qml/QtQuick/VirtualKeyboard/", "qml/QtQml/StateMachine/",
                       "qml/QtQuick/Scene3D/", "qml/QtQuick/Scene2D/", "Qt6Quick3D")):
        return False
    if rel.startswith("qml/"):
        return rel.split("/")[1] in {"QtCore","Qt","QtQuick","QtQml","QtWebEngine",
                                     "QtWebChannel","QtPositioning","QtNetwork"}
    if "/" in rel:
        return rel.startswith(("resources/", "support/"))
    if rel.startswith("Qt6"):
        return rel.startswith(("Qt6Core","Qt6Gui","Qt6Widgets","Qt6Quick","Qt6Qml",
                               "Qt6WebEngine","Qt6WebChannel","Qt6Network.","Qt6OpenGL",
                               "Qt6PrintSupport","Qt6Svg","Qt6Positioning","Qt6Pdf",
                               "Qt6Sql","Qt6Xml","Qt6ShaderTools","Qt6Concurrent","Qt6Test"))
    if rel.endswith(".pyd"):
        return rel[:-4] in {"QtCore","QtGui","QtWidgets","QtOpenGL","QtNetwork","QtQuick","QtQml",
                             "QtWebChannel","QtWebEngineQuick","QtWebEngineCore","QtPrintSupport",
                             "QtPositioning","QtPdf","QtTest"}
    return rel.endswith((".dll", ".py", ".json")) or rel == "QtWebEngineProcess.exe"


def build(root, out, version, app, test):
    filename = out / ("Tryvoha-Windows-" + version + ".zip")
    if test:
        if os.name != "nt":
            raise SystemExit("Run test-windows on Windows after the windows target")
        import tempfile
        with tempfile.TemporaryDirectory() as d, ZipFile(filename) as bundle:
            bundle.extractall(d)
            cmd = [str(Path(d) / "runtime/python.exe"), "-B", "app/desktop.py", "--self-test"]
            subprocess.run([cmd[0], "-B", str(root / "tests/test_startup.py"), "--bundle"],
                           cwd=d, check=True, timeout=25)
            subprocess.run(cmd, cwd=d, check=True, timeout=40)
        return
    win = root / "windows"
    files = {"Tryvoha.exe": compile_launcher(win, out, app), "README.md": win / "README.md",
             "LICENSE":root / "LICENSE", "MAP-LICENSE.txt":root / "MAP-LICENSE.txt",
             "POWER-LICENSES.txt":root / "kde/POWER-LICENSES.txt", "QT.md":win / "QT.md",
             "LGPL-3.txt": win / "LGPL-3.txt", "GPL-3.txt":win / "GPL-3.txt"}
    for file in app.iterdir():
        if file.suffix in {".py", ".qml", ".js", ".ico"} or file.name == "metadata.json":
            files["app/" + file.name] = file
    for sound in (app / "sounds").glob("*.wav"):
        files["app/sounds/" + sound.name] = sound
    with ZipFile(filename, "w", compression=ZIP_DEFLATED, compresslevel=5) as z:
        def write(name, src):
            info = ZipInfo(name, (2026, 1, 1, 0, 0, 0))
            info.compress_type = ZIP_DEFLATED
            info.external_attr = 0o100644 << 16
            with src, z.open(info, "w") as target:
                shutil.copyfileobj(src, target, length=1024 * 1024)
        for name, src in sorted(files.items()):
            write(name, src.open("rb"))
        for path in dependencies(win, out):
            with ZipFile(path) as dep:
                for member in dep.infolist():
                    name = member.filename
                    full = "runtime/" + name
                    if member.is_dir() or full in z.NameToInfo or not needed(name):
                        continue
                    write(full, dep.open(member))
    with ZipFile(filename) as z:
        if z.testzip() is not None:
            raise OSError("Corrupt archive")
    print(filename.name, filename.stat().st_size, "bytes")
