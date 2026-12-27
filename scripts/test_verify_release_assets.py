import json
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


if __name__ == "__main__":
    unittest.main()
