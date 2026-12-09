from contextlib import closing
import sqlite3
import tempfile
from pathlib import Path
import unittest
from annotate_seed_frequencies import annotate, FREQUENCY_SOURCE

class SeedFrequencyTests(unittest.TestCase):
    def test_scores_are_measured_not_imputed_and_japanese_unchanged(self):
        with tempfile.TemporaryDirectory() as folder:
            db = Path(folder) / "fixture.sqlite"
            with closing(sqlite3.connect(db)) as conn:
                conn.executescript("""
                    CREATE TABLE sources(id TEXT PRIMARY KEY);
                    CREATE TABLE entries(id INTEGER PRIMARY KEY, language TEXT, headword TEXT, frequency REAL);
                    INSERT INTO entries VALUES (1,'en','lucid',NULL),(2,'en','unknown',NULL),(3,'ja','猫',NULL);
                """)
                conn.execute("INSERT INTO sources VALUES (?)", (FREQUENCY_SOURCE,))
                conn.commit()
            scores = {"lucid": 3.4, "unknown": 0}
            self.assertEqual(annotate(db, scores.__getitem__), {
                "seed_frequency_measured": 1, "seed_frequency_unknown": 1})
            with closing(sqlite3.connect(db)) as conn:
                self.assertEqual(conn.execute("SELECT id,frequency FROM entries ORDER BY id").fetchall(),
                                 [(1, 3.4), (2, None), (3, None)])
                self.assertEqual(conn.execute("SELECT entry_id FROM entry_frequency_sources").fetchall(), [(1,)])
            scores["lucid"] = 0
            self.assertEqual(annotate(db, scores.__getitem__)["seed_frequency_measured"], 0)
            with closing(sqlite3.connect(db)) as conn:
                self.assertEqual(conn.execute("SELECT COUNT(*) FROM entry_frequency_sources").fetchone()[0], 0)
