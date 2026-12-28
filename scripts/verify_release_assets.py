#!/usr/bin/env python3
"""Fail closed if the reviewed legal bundle or packaged font/assets differ."""
import argparse
import hashlib
import json
import plistlib
import sqlite3
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LEGAL = ROOT / "WordOfTheDay" / "LegalResources"
REQUIRED = {
    "ATTRIBUTIONS.txt", "APP-MIT.txt", "UPSTREAM-NOTICE.txt",
    "OEWN-2025-LICENSE.txt", "WNDB-LICENSE.txt",
    "WORDFREQ-3.1.1-NOTICE.txt", "WORDFREQ-3.1.1-LICENSE.txt",
    "WORDFREQ-CREDITS.txt", "JLPT-DECKS-MIT.txt", "FSRS-6.3.1-MIT.txt",
    "CC-BY-SA-4.0.txt", "CC-BY-4.0.txt", "CC0-1.0.txt",
    "Apache-2.0.txt", "MINILM-UPSTREAM-MIT.txt", "SEMANTIC-NOTICE.txt",
    "Fraunces-OFL.txt", "Literata-OFL.txt", "Newsreader-OFL.txt",
    "SourceSerif4-OFL.txt", "Inter-OFL.txt", "SourceSans3-OFL.txt",
    "Recursive-OFL.txt",
}
FONT_NAMES = {
    "Fraunces.ttf", "Literata.ttf", "Newsreader.ttf", "SourceSerif4.ttf",
    "Inter.ttf", "SourceSans3.ttf", "Recursive.ttf",
}


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def git_blob_sha(path):
    data = path.read_bytes()
    return hashlib.sha1(f"blob {len(data)}\0".encode() + data).hexdigest()


def verify_legal(directory, manifest):
    require(directory.is_dir(), f"Missing legal bundle: {directory}")
    expected = set(manifest["files"])
    require(expected == REQUIRED, "Legal manifest does not list the complete reviewed bundle")
    require({p.name for p in directory.iterdir()} == expected | {"manifest.json"},
            f"Unexpected or missing legal files in {directory}")
    for name, digest in manifest["files"].items():
        require(sha256(directory / name) == digest, f"Legal text mismatch: {name}")


def verify_fonts(directory, fonts):
    require(len(fonts) == len(FONT_NAMES) and {f["name"] for f in fonts} == FONT_NAMES,
            "Font manifest changed")
    for font in fonts:
        require(font["license_file"] in REQUIRED, f"Missing OFL: {font['name']}")
        path = directory / font["name"]
        require(path.is_file() and git_blob_sha(path) == font["git_blob_sha"],
                f"Font missing or differs from reviewed revision: {path}")


def verify_widget_bundle(app, widget):
    """Reject a missing or incomplete extension before publishing an IPA."""
    app_info = plistlib.loads((app / "Info.plist").read_bytes())
    info = plistlib.loads((widget / "Info.plist").read_bytes())
    require(info["NSExtension"]["NSExtensionPointIdentifier"] == "com.apple.widgetkit-extension",
            "WidgetKit extension registration missing")
    require(info["CFBundleIdentifier"] == app_info["CFBundleIdentifier"] + ".widget",
            "Widget identifier does not match its containing app")
    require(app_info.get("LexuneAppGroup") == info.get("LexuneAppGroup") == "group.studio.lutera.lexune",
            "Public preview App Group configuration differs from reviewed default")
    for key in ("CFBundleShortVersionString", "CFBundleVersion"):
        require(info[key] == app_info[key], f"Widget version differs: {key}")
    executable = widget / info["CFBundleExecutable"]
    require(executable.is_file() and executable.stat().st_size > 0,
            "Widget executable missing")
    for name in ("words.json", "words_ja.json"):
        source = ROOT / "WordOfTheDay" / "Resources" / name
        require((app / name).read_bytes() == source.read_bytes(), f"App corpus differs: {name}")
        require((widget / name).read_bytes() == source.read_bytes(), f"Widget corpus differs: {name}")


def verify_app(app, manifest):
    widget = app / "PlugIns" / "WordWidgetExtension.appex"
    verify_widget_bundle(app, widget)
    for bundle in (app, widget):
        legal = bundle / "LegalResources"
        verify_legal(legal, manifest)
        require((legal / "manifest.json").read_bytes() == (LEGAL / "manifest.json").read_bytes(),
                f"Manifest mismatch in {bundle.name}")
        verify_fonts(bundle, manifest["fonts"])
    require((app / "LEXICON-NOTICE.txt").read_bytes() ==
            (ROOT / "WordOfTheDay/LexiconResources/LEXICON-NOTICE.txt").read_bytes(),
            "Dictionary notice mismatch")
    assets = app / "SemanticResources"
    require((assets / "SEMANTIC-NOTICE.txt").read_bytes() ==
            (LEGAL / "SEMANTIC-NOTICE.txt").read_bytes(), "Semantic notice mismatch")
    index = json.loads((assets / "index.json").read_text())
    reviewed = manifest["reviewed_resources"]
    require(index["model"] == reviewed["model"] and index["revision"] == reviewed["model_revision"],
            "Model revision differs from licensing review")
    dictionary = app / "lexicon.sqlite"
    require(index["databaseSHA256"] == sha256(dictionary), "Index/dictionary provenance mismatch")
    require(index["vectorsSHA256"] == sha256(assets / "vectors.int8"), "Vector digest mismatch")
    require(index["scalesSHA256"] == sha256(assets / "scales.f32"), "Scale digest mismatch")
    with sqlite3.connect(dictionary.resolve().as_uri() + "?mode=ro", uri=True) as db:
        sources = dict(db.execute("SELECT id, license FROM sources"))
        require(set(sources) == {"seed-en", "seed-ja-def", "seed-ja-jlpt", "oewn-2025", "wordfreq-3.1.1"},
                "Unreviewed dictionary source or missing pinned source")
        require(sources["oewn-2025"] == "CC-BY-4.0" and "CC-BY-SA-4.0" in sources["wordfreq-3.1.1"],
                "Dictionary source terms differ from review")
        require(db.execute("PRAGMA quick_check").fetchone() == ("ok",), "Dictionary integrity check failed")
    require(not (widget / "lexicon.sqlite").exists() and not (widget / "SemanticResources").exists(),
            "Generated assets unexpectedly bundled in widget")
    require({p.name for p in assets.iterdir()} == {
        "MiniLM.mlpackage", "vocabulary.json", "index.json", "vectors.int8",
        "scales.f32", "SEMANTIC-NOTICE.txt",
    }, "Unexpected semantic data (fixtures or unreviewed assets)")
    print("Verified exact legal bundle in app and widget, font hashes, model pin and asset boundaries.")


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--app", type=Path, help="Built .app to inspect before packaging")
    args = parser.parse_args()
    manifest = json.loads((LEGAL / "manifest.json").read_text())
    require(manifest["schema"] == 1, "Unknown legal manifest schema")
    verify_legal(LEGAL, manifest)
    if args.app is not None:
        verify_app(args.app, manifest)
    else:
        require(len(manifest["fonts"]) == len(FONT_NAMES), "Wrong font count")
        print("Verified reviewed source license bundle.")


if __name__ == "__main__":
    main()
