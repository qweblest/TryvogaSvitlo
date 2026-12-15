"""Tray integration. All alert, reminder, map and schedule logic lives in shared QML."""
import os
import re
import json
import sys
from pathlib import Path

# The embeddable Python distribution uses an isolated ._pth file.
sys.path.insert(0, str(Path(__file__).resolve().parent))
os.environ["QT_QUICK_CONTROLS_STYLE"] = "Fusion"
from startup import configure_login
from PySide6.QtCore import (QObject, Property, QRect, QSettings, QStandardPaths,
                            QUrl, Qt, Slot, QTimer, Signal, QProcess)
from PySide6.QtGui import QColor, QFont, QIcon, QPainter, QPixmap
from PySide6.QtNetwork import QLocalServer, QLocalSocket
from PySide6.QtQml import QQmlApplicationEngine
from PySide6.QtWebEngineQuick import QtWebEngineQuick
from PySide6.QtWidgets import QApplication, QMenu, QMessageBox, QSystemTrayIcon

HERE = Path(__file__).resolve().parent


def import_previous(folder):
    dest = folder / "settings.ini"
    previous = folder / "settings.txt"
    if not dest.exists() and previous.is_file():
        try:
            parts = previous.read_text(encoding="utf-8-sig").splitlines()
            if len(parts) in (3, 5) and all(v in ("0", "1") for v in parts[2:]):
                s = QSettings(str(dest), QSettings.Format.IniFormat)
                s.setValue("area", "|".join(parts[:2]) if parts[0] else "")
                for key, value in zip(["notify", "labels", "light"], parts[2:]):
                    s.setValue(key, value == "1")
                s.sync()
        except (UnicodeError, OSError):
            pass
    return QUrl.fromLocalFile(str(dest))


def time_icon(value, label):
    # Windows reserves a square in the notification area. Render HH over MM.
    px = QPixmap(64, 64)
    px.fill(QColor("#172937"))
    paint = QPainter(px)
    try:
        font = QFont("Segoe UI")
        font.setPixelSize(31)
        font.setBold(True)
        paint.setFont(font)
        paint.setPen(QColor("#ffd169" if "до" not in label else "#7ce7d9"))
        if ":" in value:
            for i, part in enumerate(value.split(":")):
                paint.drawText(QRect(0, i * 30, 64, 32), Qt.AlignCenter, part)
        else:
            paint.drawText(px.rect(), Qt.AlignCenter, "✓" if value == "Немає" else "—")
    finally:
        paint.end()
    return QIcon(px)


class Tray(QObject):
    def __init__(self, app, login):
        self.update_process = None
        self.login = login
        super().__init__(app)
        self.window = None
        self.icons = {s: QIcon(str(HERE / (s+".ico"))) for s in
                      ("Setup", "Active", "Clear", "Unknown")}
        app.setWindowIcon(self.icons["Setup"])
        self.shield = QSystemTrayIcon(self.icons["Setup"], self)
        self.power = QSystemTrayIcon(self)
        self.shield.setToolTip("Тривога")
        self.menu = QMenu()
        self.menu.addAction("Мапа", lambda: self.open("events"))
        self.menu.addAction("Графіки", lambda: self.open("power"))
        self.menu.addAction("Налаштування", lambda: self.open("settings"))
        self.menu.addSeparator()
        self.menu.addAction("Вийти", app.quit)
        for tray, view in [(self.shield, "events"), (self.power, "power")]:
            tray.setContextMenu(self.menu)
            tray.activated.connect(lambda reason, v=view: self.activate(reason, v))
            tray.messageClicked.connect(lambda v=view: self.open(v))
        if self.available:
            self.shield.show()

    releaseResult = Signal(str)

    @Slot(str, str)
    def updateRelease(self, version, digest):
        if "--self-test" in sys.argv:
            self.releaseResult.emit('{"state":"local"}')
            return
        if self.update_process is not None:
            return
        task = self.update_process = QProcess(self)
        task.setWorkingDirectory(str(HERE))
        args = ["install", version, digest] if version else ["check"]

        def finished(*_):
            if self.update_process is not task:
                return
            self.update_process = None
            output = bytes(task.readAllStandardOutput()).decode("utf-8", errors="replace")
            task.deleteLater()
            try:
                result = json.loads(output)
                if result.get("state") == "prepared":
                    folder = result["folder"]
                    if not version or sys.platform != "win32" or not re.fullmatch(r"\.tryvoha-[a-z0-9_]{8}", folder):
                        raise ValueError()
                    stage = HERE.parent / folder
                    if stage.resolve().parent != HERE.parent:
                        raise ValueError()
                    started, _pid = QProcess.startDetached(str(stage / "Apply.exe"),
                                                          ["--apply", str(os.getpid())], str(stage))
                    if not started:
                        raise OSError()
                    QApplication.instance().quit()
                    return
            except (ValueError, KeyError, OSError, TypeError):
                output = '{"state":"error"}'
            self.releaseResult.emit(output)

        task.finished.connect(finished)
        task.errorOccurred.connect(lambda e: finished() if e == QProcess.ProcessError.FailedToStart else None)
        task.start(sys.executable, ["-I", "-B", str(HERE / "updates.py")] + args)

    @Property(bool, constant=True)
    def available(self):
        return QSystemTrayIcon.isSystemTrayAvailable()

    @Slot(result=bool)
    def enabledAtLogin(self):
        return self.login is not None and self.login.target() == self.login.exe

    @Slot(bool, result=bool)
    def changeLogin(self, enabled):
        if self.login is None:
            return not enabled
        return self.login.set_enabled(enabled)

    @Slot(str, result=bool)
    def sound(self, kind):
        if kind not in ("alert", "power"):
            return False
        try:
            import winsound
            winsound.PlaySound(str(HERE / "sounds" / (kind + ".wav")),
                               winsound.SND_FILENAME | winsound.SND_ASYNC | winsound.SND_NODEFAULT)
            return True
        except (ImportError, OSError, RuntimeError):
            return False

    def activate(self, reason, view):
        if reason == QSystemTrayIcon.ActivationReason.Trigger:
            self.open(view)

    def open(self, view="events"):
        w = self.window
        if not w:
            return
        if view == "settings":
            if w.property("view") != view:
                w.settings()
        else:
            w.setProperty("view", view)
        w.showNormal()
        w.raise_()
        w.requestActivate()

    @Slot(str, str, bool, result=bool)
    def notify(self, title, body, critical):
        if not self.available or not QSystemTrayIcon.supportsMessages():
            return False
        icon = QSystemTrayIcon.MessageIcon.Warning if critical else QSystemTrayIcon.MessageIcon.Information
        tray = self.power if "світла" in title and self.power.isVisible() else self.shield
        tray.showMessage(title, body, icon, 12000)
        return True

    @Slot(str, str, str, str, str)
    def update(self, state, alert, clock, electricity, label):
        name = {"active":"Active", "partial":"Active", "clear":"Clear",
                "setup":"Setup"}.get(state, "Unknown")
        self.shield.setIcon(self.icons[name])
        self.shield.setToolTip(alert.strip()[:126])
        if clock:
            self.power.setIcon(time_icon(clock, label))
            self.power.setToolTip(electricity[:126])
        self.power.setVisible(self.available and bool(clock))


def tidy_installer():
    if sys.platform != "win32" or HERE.name != "app":
        return
    for stage in HERE.parent.glob(".tryvoha-????????"):
        try:
            if stage.resolve().parent != HERE.parent or not (stage / "finished").is_file():
                continue
            (stage / "Apply.exe").unlink(missing_ok=True)
            (stage / "new").rmdir()
            (stage / "finished").unlink()
            stage.rmdir()
        except OSError:
            pass


def main():
    QtWebEngineQuick.initialize()
    app = QApplication(sys.argv)
    app.setApplicationName("Tryvoha")
    app.styleHints().setColorScheme(Qt.ColorScheme.Light)
    app.setQuitOnLastWindowClosed(not QSystemTrayIcon.isSystemTrayAvailable())
    folder = Path(QStandardPaths.writableLocation(QStandardPaths.AppLocalDataLocation))
    folder.mkdir(parents=True, exist_ok=True)
    server = QLocalServer()
    server.setSocketOptions(QLocalServer.SocketOption.UserAccessOption)
    name = "Tryvoha-" + folder.as_posix().replace("/", "_").replace(":", "")
    peer = QLocalSocket()
    peer.connectToServer(name)
    if peer.waitForConnected(500):
        peer.disconnectFromServer()
        return 0
    if not server.listen(name):
        raise RuntimeError(server.errorString())
    settings = import_previous(folder)
    ini = folder / "settings.ini"
    login = configure_login(HERE.parent / "Tryvoha.exe", ini, "--self-test" in sys.argv)
    tray = Tray(app, login)
    engine = QQmlApplicationEngine()
    engine.rootContext().setContextProperty("TrayBridge", tray)
    engine.rootContext().setContextProperty("settingsUrl", settings)
    engine.load(QUrl.fromLocalFile(str(HERE / "Desktop.qml")))
    if not engine.rootObjects():
        QMessageBox.critical(None, "Тривога", "Перевірте, чи повністю розпаковано архів програми.")
        return 1
    tray.window = w = engine.rootObjects()[0]
    layout = QSettings(str(ini), QSettings.Format.IniFormat)
    saved = layout.value("Window/rect")
    if not isinstance(saved, QRect) or not saved.isValid():
        saved = None
    screen = app.screenAt(saved.center()) if saved else None
    bounds = (screen or app.primaryScreen()).availableGeometry()
    w.resize(min(saved.width() if saved else w.width(), bounds.width()-12),
             min(saved.height() if saved else w.height(), bounds.height()-12))
    x = saved.x() if screen else bounds.right()-w.width()-12
    y = saved.y() if screen else bounds.bottom()-w.height()-12
    w.setPosition(max(bounds.left(), min(x, bounds.right()-w.width())),
                  max(bounds.top(), min(y, bounds.bottom()-w.height())))

    def remember_size(*args):
        if w.isVisible() and w.visibility() != w.Visibility.Minimized and "--self-test" not in sys.argv:
            layout.setValue("Window/rect", w.geometry())

    for signal in [w.xChanged, w.yChanged, w.widthChanged, w.heightChanged]:
        signal.connect(remember_size)

    def reopen():
        while server.hasPendingConnections():
            server.nextPendingConnection().deleteLater()
        tray.open()

    server.newConnection.connect(reopen)
    if "--self-test" in sys.argv:
        QTimer.singleShot(300, lambda: tray.open("power"))
        QTimer.singleShot(500, lambda: tray.open("settings"))
        QTimer.singleShot(750, app.quit)
    QTimer.singleShot(5000, tidy_installer)
    result = app.exec()
    server.close()
    tray.shield.hide()
    tray.power.hide()
    w.hide()
    del engine
    return result


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:
        if QApplication.instance():
            QMessageBox.critical(None, "Тривога", str(exc))
        raise
