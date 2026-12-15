"""Test the shortcut inside a temporary directory, never in the user's Startup folder."""
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest

if len(sys.argv) > 1 and sys.argv[1] == "--bundle":
    sys.path.insert(0, str(Path.cwd() / "app"))
    del sys.argv[1]
else:
    sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "windows"))

from startup import initialize, configure_login


class StartupTest(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.folder = Path(tmp.name).resolve()
        self.startup = self.folder / "Старт"
        self.ini = self.folder / "settings.ini"
        self.exe = self.folder / "Tryvoha.exe"
        self.exe.touch()

    def test_login(self):
        self.assertIsNone(configure_login(self.exe, self.ini, True))
        self.assertFalse(self.ini.exists())
        first = initialize(self.exe, self.ini, self.startup)
        self.assertEqual(first.target(), self.exe)
        self.assertTrue(first.set_enabled(True))
        moved = self.folder / "Нова версія" / self.exe.name
        moved.parent.mkdir()
        moved.touch()
        second = initialize(moved, self.ini, self.startup)
        self.assertEqual(second.target(), moved)
        self.assertTrue(second.set_enabled(False))
        self.assertIsNone(initialize(moved, self.ini, self.startup).target())
        self.assertTrue(second.set_enabled(True))
        second.link.unlink()
        self.assertIsNone(initialize(moved, self.ini, self.startup).target())

    def test_other_file(self):
        self.startup.mkdir()
        other = self.startup / "Tryvoha.lnk"
        other.write_text("unrelated")
        link = initialize(self.exe, self.ini, self.startup)
        self.assertFalse(link.set_enabled(True))
        self.assertFalse(link.set_enabled(False))
        self.assertEqual(other.read_text(), "unrelated")


if __name__ == "__main__":
    unittest.main()
