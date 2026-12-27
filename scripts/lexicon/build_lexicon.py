"""Build lexune's versioned SQLite lexicon from the inherited seed corpora.

No downloads, third-party packages, or changes to existing word IDs. The output
is a development artifact, not yet read by the iOS app.
"""
import argparse
import hashlib
import json
import sqlite3
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SCHEMA_VERSION = 1
SCHEMA = """
PRAGMA foreign_keys = ON;
CREATE TABLE sources (
    id TEXT PRIMARY KEY, name TEXT NOT NULL, url TEXT NOT NULL,
    license TEXT NOT NULL, attribution TEXT NOT NULL
);
CREATE TABLE entries (
    id INTEGER PRIMARY KEY, language TEXT NOT NULL, headword TEXT NOT NULL,
    reading TEXT, difficulty INTEGER NOT NULL CHECK(difficulty BETWEEN 1 AND 6),
    frequency REAL, UNIQUE(language, headword)
);
CREATE TABLE senses (
    id TEXT PRIMARY KEY, entry_id INTEGER NOT NULL REFERENCES entries(id),
    pos TEXT NOT NULL, definition TEXT NOT NULL,
    source_id TEXT NOT NULL REFERENCES sources(id), source_key TEXT NOT NULL,
    UNIQUE(entry_id, source_id, source_key)
);
CREATE TABLE entry_sources (
    entry_id INTEGER NOT NULL REFERENCES entries(id), source_id TEXT NOT NULL REFERENCES sources(id),
    PRIMARY KEY(entry_id, source_id)
);
CREATE TABLE examples (
    id TEXT PRIMARY KEY, sense_id TEXT NOT NULL REFERENCES senses(id),
    text TEXT NOT NULL, source_id TEXT NOT NULL REFERENCES sources(id)
);
CREATE TABLE relationships (
    from_sense TEXT NOT NULL REFERENCES senses(id), to_sense TEXT NOT NULL REFERENCES senses(id),
    kind TEXT NOT NULL, source_id TEXT NOT NULL REFERENCES sources(id),
    PRIMARY KEY(from_sense, to_sense, kind, source_id)
);
CREATE TABLE tags (
    entry_id INTEGER NOT NULL REFERENCES entries(id), tag TEXT NOT NULL,
    source_id TEXT NOT NULL REFERENCES sources(id), PRIMARY KEY(entry_id, tag, source_id)
);
CREATE INDEX entries_lookup ON entries(language, headword COLLATE NOCASE);
CREATE INDEX senses_entry ON senses(entry_id);
"""
SOURCES = [
    ("seed-en", "A New Word Every Day: English corpus",
     "https://github.com/lukefwalton/a-new-word-every-day", "CC0-1.0", "Luke F. Walton"),
    ("seed-ja-def", "A New Word Every Day: Japanese definitions",
     "https://github.com/lukefwalton/a-new-word-every-day", "See upstream NOTICE",
     "Luke F. Walton; preserve upstream notices"),
    ("seed-ja-jlpt", "JLPT vocabulary data via open-anki-jlpt-decks",
     "https://github.com/jamsinclair/open-anki-jlpt-decks", "CC BY (version not specified by original sharing page; upstream cites 4.0)",
     "Jonathan Waller (tanos.co.uk), via jamsinclair/open-anki-jlpt-decks"),
]

def stable_id(word, lang):
    key = word if lang == "en" else f"{lang}:{word}"
    return int(hashlib.sha1(key.encode("utf-8")).hexdigest()[:13], 16)

def nonempty(value):
    return isinstance(value, str) and bool(value.strip())

def validate(row, lang):
    if not isinstance(row, dict):
        raise ValueError("Expected an object")
    for key in ("word", "pos", "definition"):
        if not nonempty(row.get(key)):
            raise ValueError(f"Invalid {key}: {row}")
    if row.get("lang", "en") != lang:
        raise ValueError(f"Language mismatch: {row['word']}")
    if type(row.get("id")) is not int or row["id"] != stable_id(row["word"], lang):
        raise ValueError(f"Unstable word ID: {row['word']}")
    if type(row.get("band")) is not int or not 1 <= row["band"] <= (6 if lang == "en" else 5):
        raise ValueError(f"Invalid band: {row['word']}")
    if row["pos"] not in ({"n", "v", "adj", "adv"} if lang == "en" else {"n", "v", "adj", "adv", "expr"}):
        raise ValueError(f"Invalid part of speech: {row['word']}")
    if row.get("reading") is not None and not nonempty(row["reading"]):
        raise ValueError(f"Invalid reading: {row['word']}")

def build(english, japanese, output):
    output = Path(output)
    output.parent.mkdir(parents=True, exist_ok=True)
    # Write beside the destination, then atomically replace only on success.
    with tempfile.TemporaryDirectory(dir=output.parent) as tmp:
        db = Path(tmp) / "lexicon.sqlite"
        conn = sqlite3.connect(db)
        try:
            conn.executescript(SCHEMA)
            conn.execute(f"PRAGMA user_version = {SCHEMA_VERSION}")
            conn.executemany("INSERT INTO sources VALUES (?,?,?,?,?)", SOURCES)
            for lang, path in (("en", english), ("ja", japanese)):
                rows = json.loads(Path(path).read_text(encoding="utf-8"))
                if not isinstance(rows, list) or not rows:
                    raise ValueError(f"Expected nonempty corpus: {path}")
                for row in rows:
                    validate(row, lang)
                    entry_id = row["id"]
                    definition_source = "seed-en" if lang == "en" else "seed-ja-def"
                    headword_source = "seed-en" if lang == "en" else "seed-ja-jlpt"
                    conn.execute("INSERT INTO entries VALUES (?,?,?,?,?,NULL)",
                                 (entry_id, lang, row["word"], row.get("reading"), row["band"]))
                    conn.execute("INSERT INTO entry_sources VALUES (?,?)", (entry_id, headword_source))
                    conn.execute("INSERT INTO senses VALUES (?,?,?,?,?,?)",
                                 (f"{definition_source}:{entry_id}", entry_id, row["pos"],
                                  row["definition"], definition_source, str(entry_id)))
            if conn.execute("PRAGMA foreign_key_check").fetchall():
                raise ValueError("Foreign key violations")
            conn.commit()
            if conn.execute("PRAGMA integrity_check").fetchone()[0] != "ok":
                raise ValueError("Database integrity check failed")
            counts = dict(conn.execute("SELECT language, COUNT(*) FROM entries GROUP BY language"))
        finally:
            conn.close()
        db.replace(output)
    return counts

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    resources = ROOT / "WordOfTheDay/Resources"
    parser.add_argument("--english", type=Path, default=resources / "words.json")
    parser.add_argument("--japanese", type=Path, default=resources / "words_ja.json")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    if output in {args.english.resolve(), args.japanese.resolve()}:
        parser.error("Output cannot overwrite an input corpus")
    print(build(args.english, args.japanese, output))

if __name__ == "__main__":
    main()
