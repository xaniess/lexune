from contextlib import closing
import json
from pathlib import Path
import sqlite3
import tempfile
import unittest

from build_lexicon import build, stable_id
from import_wordnet import enrich


class FakeSynset:
    id = "fixture-synset"

    def definition(self):
        return "a fixture definition"


class FakeSense:
    def __init__(self, name):
        self.id = name

    def synset(self):
        return FakeSynset()


class FakeWord:
    pos = "a"

    def __init__(self, name):
        self.name = name

    def lemma(self):
        return self.name

    def senses(self):
        return [FakeSense(self.name)]


class FakeWordnet:
    def words(self, form):
        return [FakeWord(form), FakeWord("unrelated")]


class WordnetTests(unittest.TestCase):
    def test_idempotent_and_preserves_seed(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            en, ja, db = (root / name for name in ("en.json", "ja.json", "test.sqlite"))
            rows = [{"id": stable_id(w, "en"), "word": w, "pos": "adj",
                     "definition": "seed", "band": 2} for w in ("adept", "skilled")]
            en.write_text(json.dumps(rows), encoding="utf-8")
            ja.write_text(json.dumps([{"id": stable_id("猫", "ja"), "word": "猫",
                "reading": "ねこ", "definition": "cat", "lang": "ja", "band": 1, "pos": "n"}]),
                encoding="utf-8")
            build(en, ja, db)
            first = enrich(db, FakeWordnet())
            self.assertEqual(first, enrich(db, FakeWordnet()))
            self.assertEqual(first["matched_entries"], 2)
            self.assertEqual(first["wordnet_senses"], 2)
            self.assertEqual(first["directed_synonym_links"], 2)
            with closing(sqlite3.connect(db)) as conn:
                self.assertEqual(conn.execute("SELECT COUNT(*) FROM entries").fetchone()[0], 3)
                self.assertEqual(conn.execute("SELECT COUNT(*) FROM senses WHERE source_id='seed-en'").fetchone()[0], 2)
                self.assertEqual(conn.execute("SELECT COUNT(*) FROM senses WHERE pos='adj'").fetchone()[0], 4)


if __name__ == "__main__":
    unittest.main()
