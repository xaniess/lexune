import json
import plistlib
import shutil
import tempfile
import unittest
from pathlib import Path

import verify_release_assets as verify


class ReleaseAssetTests(unittest.TestCase):
    def setUp(self):
        self.manifest = json.loads((verify.LEGAL / "manifest.json").read_text())
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)

    def test_complete_checked_in_bundle(self):
        verify.verify_legal(verify.LEGAL, self.manifest)

    def test_missing_and_tampered_legal_texts_are_rejected(self):
        copy = self.root / "LegalResources"
        shutil.copytree(verify.LEGAL, copy)
        verify.verify_legal(copy, self.manifest)
        notice = copy / "CC-BY-SA-4.0.txt"
        notice.write_text("wrong terms")
        with self.assertRaises(ValueError):
            verify.verify_legal(copy, self.manifest)
        notice.unlink()
        with self.assertRaises(ValueError):
            verify.verify_legal(copy, self.manifest)

    def test_font_digest_check_rejects_an_unreviewed_blob(self):
        fonts = []
        for name in verify.FONT_NAMES:
            path = self.root / name
            path.write_bytes(b"fixture, not a real font")
            fonts.append(dict(name=name, license_file="Fraunces-OFL.txt", git_blob_sha=verify.git_blob_sha(path)))
        verify.verify_fonts(self.root, fonts)
        (self.root / "Inter.ttf").write_bytes(b"modified fixture")
        with self.assertRaises(ValueError):
            verify.verify_fonts(self.root, fonts)

    def test_widget_bundle_rejects_missing_executable_and_wrong_registration(self):
        app = self.root / "Lexune.app"
        widget = app / "PlugIns" / "WordWidgetExtension.appex"
        widget.mkdir(parents=True)
        common = dict(CFBundleShortVersionString="0.0.7", CFBundleVersion="7", LexuneAppGroup="group.studio.lutera.lexune")
        (app / "Info.plist").write_bytes(plistlib.dumps(dict(common, CFBundleIdentifier="studio.lutera.lexune")))
        info = dict(common, CFBundleIdentifier="studio.lutera.lexune.widget",
                    CFBundleExecutable="WordWidgetExtension",
                    NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"})
        (widget / "Info.plist").write_bytes(plistlib.dumps(info))
        with self.assertRaisesRegex(ValueError, "executable missing"):
            verify.verify_widget_bundle(app, widget)
        (widget / "WordWidgetExtension").write_bytes(b"fixture")
        for name in ("words.json", "words_ja.json"):
            source = verify.ROOT / "WordOfTheDay" / "Resources" / name
            shutil.copyfile(source, app / name)
            shutil.copyfile(source, widget / name)
        verify.verify_widget_bundle(app, widget)
        (widget / "words.json").write_bytes(b"wrong words")
        with self.assertRaisesRegex(ValueError, "Widget corpus differs"):
            verify.verify_widget_bundle(app, widget)
        info["NSExtension"]["NSExtensionPointIdentifier"] = "wrong"
        (widget / "Info.plist").write_bytes(plistlib.dumps(info))
        with self.assertRaisesRegex(ValueError, "registration missing"):
            verify.verify_widget_bundle(app, widget)


if __name__ == "__main__":
    unittest.main()
