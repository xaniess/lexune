#!/usr/bin/env python3
"""Personalize a validated Lexune preview's two Info.plists before re-signing.

No credentials or provisioning files are read, and nothing is uploaded.
The output is deliberately NOT installable until re-signed by an authorized
signer. All other entries, including licenses and executables, are preserved.
"""
import argparse
import copy
import hashlib
import os
import plistlib
import re
import tempfile
import zipfile
from pathlib import Path

DEFAULT_GROUP = "group.studio.lutera.lexune"
KEY = "LexuneAppGroup"
APP = "Payload/WordOfTheDay.app/"
WIDGET = APP + "PlugIns/WordWidgetExtension.appex/"
PLISTS = (APP + "Info.plist", WIDGET + "Info.plist")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def personalize(source, output, group):
    source, output = Path(source), Path(output)
    require(re.fullmatch(r"group\.[A-Za-z0-9._-]+", group), "Invalid App Group identifier")
    require(source.resolve() != output.resolve(), "Use a new output file")
    require(not output.exists(), "Output already exists")
    require(output.parent.is_dir(), "Output directory must exist")
    with zipfile.ZipFile(source) as zin:
        names = zin.namelist()
        require(len(names) == len(set(names)), "Duplicate archive members")
        require(all(name in names for name in PLISTS), "Expected app and widget Info.plists")
        require(not any(n.endswith("embedded.mobileprovision") for n in names),
                "Use an unsigned/ad-hoc preview, not an already provisioned IPA")
        originals = {name: plistlib.loads(zin.read(name)) for name in PLISTS}
        app, widget = (originals[name] for name in PLISTS)
        require(app.get(KEY) == widget.get(KEY) == DEFAULT_GROUP,
                "Input is not an unmodified configurable Lexune preview")
        require(widget.get("CFBundleIdentifier") == app.get("CFBundleIdentifier") + ".widget",
                "Unexpected widget identifier")
        require(widget.get("NSExtension", {}).get("NSExtensionPointIdentifier") == "com.apple.widgetkit-extension",
                "Expected WidgetKit extension")
        for prefix, info in ((APP, app), (WIDGET, widget)):
            require(prefix + info["CFBundleExecutable"] in names, "Missing executable")
            require(prefix + "LegalResources/manifest.json" in names, "Missing legal manifest")
        replacements = {}
        for name, info in originals.items():
            info[KEY] = group
            raw = zin.read(name)
            fmt = plistlib.FMT_BINARY if raw.startswith(b"bplist00") else plistlib.FMT_XML
            replacements[name] = plistlib.dumps(info, fmt=fmt, sort_keys=False)
        fd, temp = tempfile.mkstemp(prefix=".lexune-personal-", suffix=".ipa", dir=output.parent)
        os.close(fd)
        try:
            with zipfile.ZipFile(temp, "w", allowZip64=True) as zout:
                zout.comment = zin.comment
                for member in zin.infolist():
                    data = replacements[member.filename] if member.filename in replacements else zin.read(member)
                    zout.writestr(copy.copy(member), data)
            with zipfile.ZipFile(temp) as check:
                require(check.namelist() == names, "Archive members changed")
                require(check.testzip() is None, "Invalid output archive")
                for name in names:
                    if name in replacements:
                        require(plistlib.loads(check.read(name))[KEY] == group, "Group override missing")
                    else:
                        require(hashlib.sha256(check.read(name)).digest() ==
                                hashlib.sha256(zin.read(name)).digest(), "Unexpected change: " + name)
            # Refuse to overwrite a file even if another process created it.
            os.link(temp, output)
        finally:
            os.unlink(temp)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--group", required=True, help="Exact authorized App Group")
    args = parser.parse_args()
    personalize(args.source, args.output, args.group)
    print("Personal preview created. Re-sign both targets with the authorized profile before installation.")


if __name__ == "__main__":
    main()
