import plistlib
import tempfile
import unittest
import zipfile
from pathlib import Path
from configure_sideload_group import personalize, APP, WIDGET, PLISTS, KEY, DEFAULT_GROUP


class PersonalizeTests(unittest.TestCase):
    def test_only_info_plists_change(self):
        with tempfile.TemporaryDirectory() as tmp:
            source, output = Path(tmp) / "source.ipa", Path(tmp) / "personal.ipa"
            app = dict(CFBundleIdentifier="studio.lutera.lexune", CFBundleExecutable="WordOfTheDay")
            widget = dict(CFBundleIdentifier="studio.lutera.lexune.widget", CFBundleExecutable="Widget",
                          NSExtension={"NSExtensionPointIdentifier": "com.apple.widgetkit-extension"})
            app[KEY] = widget[KEY] = DEFAULT_GROUP
            with zipfile.ZipFile(source, "w") as z:
                for path, info, prefix in zip(PLISTS, [app, widget], [APP, WIDGET]):
                    z.writestr(path, plistlib.dumps(info, fmt=plistlib.FMT_BINARY))
                    z.writestr(prefix + info["CFBundleExecutable"], b"unchanged executable")
                    z.writestr(prefix + "LegalResources/manifest.json", b"unchanged manifest")
            with self.assertRaises(ValueError):
                personalize(source, output, "wrong")
            personalize(source, output, "group.example.personal")
            with zipfile.ZipFile(source) as a, zipfile.ZipFile(output) as b:
                self.assertEqual(a.namelist(), b.namelist())
                for name in a.namelist():
                    if name in PLISTS:
                        p, q = plistlib.loads(a.read(name)), plistlib.loads(b.read(name))
                        self.assertEqual(q.pop(KEY), "group.example.personal")
                        p.pop(KEY)
                        self.assertEqual(p, q)
                    else:
                        self.assertEqual(a.read(name), b.read(name))
            with self.assertRaises(ValueError):
                personalize(source, output, "group.example.other")


if __name__ == "__main__":
    unittest.main()
