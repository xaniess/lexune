import json
import sqlite3
import tempfile
import unittest
from pathlib import Path
from contextlib import closing

from build_lexicon import build, stable_id

class LexiconTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.root = Path(self.tmp.name)
        self.en = self.root / "en.json"
        self.ja = self.root / "ja.json"
        self.db = self.root / "lexicon.sqlite"
        self.row = {"id": stable_id("adept", "en"), "word": "adept", "pos": "adj",
                    "definition": "skillful", "band": 1}
        self.en.write_text(json.dumps([self.row]), encoding="utf-8")
        self.ja.write_text(json.dumps([{"id": stable_id("猫", "ja"), "lang": "ja",
            "word": "猫", "reading": "ねこ", "pos": "n", "definition": "cat", "band": 1}]),
            encoding="utf-8")

    def test_preserves_ids_and_provenance(self):
        self.assertEqual(build(self.en, self.ja, self.db), {"en": 1, "ja": 1})
        with closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("PRAGMA user_version").fetchone()[0], 1)
            self.assertEqual(conn.execute("SELECT id FROM entries WHERE language='en'").fetchone()[0],
                             self.row["id"])
            self.assertEqual(conn.execute("SELECT source_id FROM senses WHERE definition='cat'").fetchone()[0],
                             "seed-ja-def")
            self.assertEqual(conn.execute("SELECT source_id FROM entry_sources WHERE entry_id=?",
                             (stable_id("猫", "ja"),)).fetchone()[0], "seed-ja-jlpt")

    def test_bad_id_does_not_replace_previous_database(self):
        build(self.en, self.ja, self.db)
        before = self.db.read_bytes()
        self.en.write_text(json.dumps([dict(self.row, id=1)]), encoding="utf-8")
        with self.assertRaises(ValueError):
            build(self.en, self.ja, self.db)
        self.assertEqual(self.db.read_bytes(), before)

    def test_duplicate_entry_rejected(self):
        self.en.write_text(json.dumps([self.row, self.row]), encoding="utf-8")
        with self.assertRaises(sqlite3.IntegrityError):
            build(self.en, self.ja, self.db)
        self.assertFalse(self.db.exists())

if __name__ == "__main__":
    unittest.main()
