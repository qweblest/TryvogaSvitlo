"""Per-user login shortcut for the portable distribution."""
import os
import sys
from pathlib import Path
from uuid import uuid4

from PySide6.QtCore import QFile, QFileInfo, QSettings


class LoginShortcut:
    def __init__(self, executable, directory, previous=None):
        self.exe = Path(executable).absolute()
        self.previous = Path(previous) if previous else self.exe
        self.link = Path(directory) / "Tryvoha.lnk"

    def target(self):
        path = QFileInfo(str(self.link)).symLinkTarget()
        return Path(path) if path else None

    def set_enabled(self, enabled):
        old = self.target()
        if os.path.lexists(self.link) and (not old or old.name.lower() != "tryvoha.exe" or
                                          old not in (self.exe, self.previous)):
            return False
        try:
            if not enabled:
                if old == self.exe:
                    self.link.unlink()
                return not os.path.lexists(self.link)
            if not self.exe.is_file():
                return False
            if old == self.exe:
                return True
            self.link.parent.mkdir(exist_ok=True, parents=True)
            temp = self.link.with_name("Tryvoha-" + uuid4().hex + ".lnk")
            if not QFile.link(str(self.exe), str(temp)):
                return False
            try:
                os.replace(temp, self.link)
            finally:
                if os.path.lexists(temp):
                    temp.unlink()
            return self.target() == self.exe
        except OSError:
            return False


def configure_login(exe, ini, testing):
    if (testing or sys.platform != "win32" or not os.environ.get("APPDATA") or
            not exe.is_file() or not (exe.parent / "runtime/pythonw.exe").is_file()):
        return None
    directory = Path(os.environ["APPDATA"]) / "Microsoft/Windows/Start Menu/Programs/Startup"
    return initialize(exe, ini, directory)


def initialize(exe, ini, directory):
    config = QSettings(str(ini), QSettings.Format.IniFormat)
    previous = config.value("launcherPath", "")
    shortcut = LoginShortcut(exe, directory, previous)
    # Install once. Moving a portable copy only updates our existing shortcut.
    # A user who deleted the link should keep it disabled.
    if not previous or shortcut.target() == Path(previous):
        shortcut.set_enabled(True)
    config.setValue("launcherPath", str(exe))
    config.sync()
    return shortcut
