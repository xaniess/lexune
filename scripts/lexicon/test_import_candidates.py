from contextlib import closing
import csv
import json
from pathlib import Path
import sqlite3
import tempfile
import unittest

from build_lexicon import build, stable_id
from import_wordnet import enrich
from import_candidates import import_candidates
from test_import_wordnet import FakeWordnet


class ImportCandidateTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        en, ja, self.db, self.csv = (root / name for name in ("en.json", "ja.json", "test.sqlite", "words.csv"))
        en.write_text(json.dumps([{"id": stable_id("adept", "en"), "word": "adept",
            "pos": "adj", "definition": "skillful", "band": 1}]), encoding="utf-8")
        ja.write_text(json.dumps([{"id": stable_id("猫", "ja"), "word": "猫",
            "pos": "n", "definition": "cat", "band": 1, "lang": "ja"}]), encoding="utf-8")
        build(en, ja, self.db)
        self.net = FakeWordnet()
        enrich(self.db, self.net)

    def write(self, rows):
        with self.csv.open("w", encoding="utf-8", newline="") as handle:
            writer = csv.writer(handle)
            writer.writerow(["headword", "zipf_frequency", "parts_of_speech", "frequency_tier"])
            writer.writerows(rows)

    def test_stage_is_idempotent_and_isolated(self):
        self.write([("lucid", 3.4, "adj", "moderate"), ("adept", 3.5, "adj", "moderate")])
        first = import_candidates(self.db, self.csv, self.net)
        self.assertEqual(first, import_candidates(self.db, self.csv, self.net))
        self.assertEqual(first["imported"], 1)
        self.assertEqual(first["skipped"], 1)
        with closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("SELECT COUNT(*) FROM entries").fetchone()[0], 2)
            self.assertEqual(conn.execute("SELECT id FROM candidate_entries").fetchone()[0], stable_id("lucid", "en"))
            self.assertEqual(conn.execute("SELECT COUNT(*) FROM candidate_senses").fetchone()[0], 1)
            self.assertEqual(conn.execute("SELECT COUNT(*) FROM senses WHERE source_id='seed-en'").fetchone()[0], 1)

    def test_invalid_csv_preserves_snapshot(self):
        self.write([("lucid", 3.4, "adj", "moderate")])
        import_candidates(self.db, self.csv, self.net)
        self.write([("lucid", 3.4, "adj", "frequent")])
        with self.assertRaises(ValueError):
            import_candidates(self.db, self.csv, self.net)
        with closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("SELECT headword FROM candidate_entries").fetchone()[0], "lucid")

    def test_empty_import_rolls_back(self):
        self.write([("lucid", 3.4, "adj", "moderate")])
        import_candidates(self.db, self.csv, self.net)
        self.write([("adept", 3.5, "adj", "moderate")])
        with self.assertRaises(ValueError):
            import_candidates(self.db, self.csv, self.net)
        with closing(sqlite3.connect(self.db)) as conn:
            self.assertEqual(conn.execute("SELECT headword FROM candidate_entries").fetchone()[0], "lucid")


if __name__ == "__main__":
    unittest.main()
