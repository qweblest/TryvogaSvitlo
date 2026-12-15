import hashlib
from io import BytesIO
import json
from pathlib import Path
import sys
import unittest
from unittest.mock import patch
from zipfile import ZipFile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "kde/contents/code"))
import updates as u

REPO = "example/Tryvoha"


def release(tag="1.10.0", digest="a"*64):
    return {"tag_name":"v"+tag, "draft":False, "prerelease":False,
            "assets":[{"name":u.asset_name(tag, win), "state":"uploaded",
                       "digest":"sha256:"+digest} for win in (False, True)]}


def package(extra=None):
    stream = BytesIO()
    with ZipFile(stream, "w") as z:
        z.writestr("metadata.json", json.dumps({"KPlugin":{"Id":u.APP_ID, "Version":"1.10.0"},
                                              "X-Tryvoha-Repository":REPO}))
        z.writestr("contents/ui/main.qml", "import QtQuick")
        z.writestr("contents/code/updates.py", "pass")
        if extra:
            z.writestr(extra, "test")
    return stream.getvalue()


class Updates(unittest.TestCase):
    def test_channels(self):
        for win in (False, True):
            self.assertEqual(u.select(release(), "1.9.9", win)["state"], "available")
            self.assertEqual(u.select(release(), "1.10.0", win)["state"], "current")
            self.assertEqual(u.select(release(), "2.0.0", win)["state"], "current")
            self.assertEqual(u.select(dict(release(), draft=True), "1.0.0", win)["state"], "current")
            self.assertEqual(u.select(dict(release(), prerelease=True), "1.0.0", win)["state"], "current")
            with self.assertRaises(ValueError):
                u.select(release(digest="bad"), "1.0.0", win)
            with self.assertRaises(ValueError):
                u.select(dict(release(),assets=[]), "1.0.0", win)

    def test_validation(self):
        for url in ("http://github.com/releases", "https://github.com.example.org", "file:///tmp",
                    "https://github.com@other.org/file"):
            with self.assertRaises(ValueError):
                u.validate_url(url)
        for name in ("v1.2.3", "1.2.3;file", "2.0.0-rc", "1.2.3.4", "1.03.0", "12345678.2.1"):
            with self.assertRaises(ValueError):
                u.version(name)
        for repo in ("evil.org/owner/repo","../repo","hello/a?b"):
            with self.assertRaises(ValueError):
                u.install(repo,"1.0.0","1.1.0","a"*64,False)

    def test_archive(self):
        with ZipFile(BytesIO(package())) as z:
            u.verify_zip(z,REPO,"1.10.0",False)
            for repo,tag in (("other/repo", "1.10.0"), (REPO, "1.10.1")):
                with self.assertRaises(ValueError):
                    u.verify_zip(z,repo,tag,False)
        for name in ("../bad","/etc/config","a\\b","C:/file","METADATA.JSON"):
            with ZipFile(BytesIO(package(name))) as z, self.assertRaises(ValueError):
                u.verify_zip(z,REPO,"1.10.0",False)

    def test_confirmed_asset_only(self):
        blob=package()
        digest=hashlib.sha256(blob).hexdigest()
        for offer,download,expected in [(digest,blob,True), ("b"*64,blob,False), (digest,blob+b"!",False)]:
            def fetch(url,limit,sink=None):
                if sink is None:
                    return release(digest=offer)
                self.assertEqual(url,"https://github.com/example/Tryvoha/releases/download/v1.10.0/tryvoha-1.10.0.plasmoid")
                sink.write(download)
                return hashlib.sha256(download).hexdigest()
            with patch.object(u,"fetch",fetch), patch.object(u.subprocess,"run") as run:
                if expected:
                    self.assertEqual(u.install(REPO,"1.9.1","1.10.0",digest,False)["state"],"installed")
                    self.assertEqual(run.call_args.args[0][:4],["kpackagetool6","-t","Plasma/Applet","-u"])
                else:
                    with self.assertRaises(ValueError):
                        u.install(REPO,"1.9.1","1.10.0",digest,False)
                    run.assert_not_called()


if __name__=="__main__":
    unittest.main()
