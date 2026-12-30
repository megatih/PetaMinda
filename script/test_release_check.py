"""Regression tests for the local Release checker, no build required."""
from copy import deepcopy
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import plistlib
import unittest

import release_check as check


class ReleaseTests(unittest.TestCase):
    def test_declared_capabilities(self):
        values = check.plist(check.ROOT / "Config/PetaMinda.entitlements")
        for name in ("app-sandbox", "files.user-selected.read-write", "device.audio-input"):
            values["com.apple.security." + name] = True
        check.permissions(values)
        for change in ({"com.apple.security.network.client": True},
                       {"com.apple.security.network.server": True},
                       {"com.apple.security.get-task-allow": True},
                       {"other": False}, {"com.apple.security.app-sandbox": 1},
                       {"com.apple.security.print": False}):
            with self.subTest(change=change), self.assertRaises(ValueError):
                check.permissions({**values, **change})
        del values["com.apple.security.files.bookmarks.app-scope"]
        with self.assertRaises(ValueError):
            check.permissions(values)

    def test_privacy(self):
        values = check.plist(check.ROOT / "PetaMinda/PrivacyInfo.xcprivacy")
        check.privacy(values)
        for key, change in (
                ("NSPrivacyTracking", True), ("NSPrivacyTrackingDomains", ["example.org"]),
                ("NSPrivacyCollectedDataTypes", [{}]), ("NSPrivacyAccessedAPITypes", [])):
            with self.subTest(change=change), self.assertRaises(ValueError):
                check.privacy({**values, key: change})
        api = values["NSPrivacyAccessedAPITypes"]
        api[0]["NSPrivacyAccessedAPITypeReasons"].append("unknown")
        with self.assertRaises(ValueError):
            check.privacy(values)
        api[0]["NSPrivacyAccessedAPITypeReasons"].pop()
        api.append(api[0])
        with self.assertRaises(ValueError):
            check.privacy(values)

    def test_document_roles(self):
        original = check.plist(check.ROOT / "Config/AppInfo.plist")
        check.documents(original)
        for index, role in enumerate(("Viewer", "Editor", "Editor", "Editor")):
            info = deepcopy(original)
            info["CFBundleDocumentTypes"][index]["CFBundleTypeRole"] = role
            with self.assertRaises(ValueError):
                check.documents(info)
        info = deepcopy(original)
        info["CFBundleDocumentTypes"][0]["LSTypeIsPackage"] = False
        with self.assertRaises(ValueError):
            check.documents(info)
        info = deepcopy(original)
        info["UTImportedTypeDeclarations"][0]["UTTypeTagSpecification"]["public.filename-extension"] += ["exe"]
        with self.assertRaises(ValueError):
            check.documents(info)
        original["CFBundleDocumentTypes"].append(original["CFBundleDocumentTypes"][0])
        with self.assertRaises(ValueError):
            check.documents(original)

    def test_metadata(self):
        original = check.plist(check.ROOT / "Config/AppInfo.plist")
        original.update(check.EXPECTED)
        check.identity(original)
        for key in check.EXPECTED:
            with self.subTest(key=key), self.assertRaises(ValueError):
                check.identity({**original, key: "changed"})
        del original["NSMicrophoneUsageDescription"]
        with self.assertRaises(ValueError):
            check.identity(original)

    def test_lock_drift(self):
        check.pins()
        raw = json.loads((check.ROOT / "Packages/MindaKit/Package.resolved").read_text())
        check.check_pin(raw)
        raw["pins"][0]["state"]["revision"] = "different"
        with self.assertRaises(ValueError):
            check.check_pin(raw)
        with self.assertRaises(ValueError):
            check.check_pin({"pins": []})

    def test_resource_copies(self):
        with TemporaryDirectory() as root:
            folder = Path(root)
            original = folder / "source"
            installed = folder / "app"
            data = plistlib.dumps({"note": "Hello"})
            original.write_bytes(data)
            installed.mkdir()
            copy = installed / "License"
            copy.write_bytes(data)
            check.same(original, copy)
            copy.write_bytes(b"other")
            with self.assertRaises(ValueError):
                check.same(original, copy)
            copy.unlink()
            copy.symlink_to(original)
            with self.assertRaises(ValueError):
                check.same(original, copy)
            with self.assertRaises(ValueError):
                check.inventory(installed, {"License"})
            copy.unlink()
            copy.write_bytes(data)
            check.inventory(installed, {"License"})
            (installed / "Example.imx").write_bytes(b"unexpected")
            with self.assertRaises(ValueError):
                check.inventory(installed, {"License"})


if __name__ == "__main__":
    unittest.main()
