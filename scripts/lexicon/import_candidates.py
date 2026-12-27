"""Import frequency-ranked WordNet candidates into a separate dictionary staging area.

Existing curated entries, IDs and review data are untouched. Candidates have
no assigned difficulty and cannot enter the discovery feed by accident.
"""
import argparse
import csv
from contextlib import closing
from pathlib import Path
import sqlite3

from build_lexicon import stable_id
from import_wordnet import SOURCE, SPEC, POS
from select_candidates import FORM, tier

FREQUENCY_SOURCE = "wordfreq-3.1.1"


def read_candidates(path):
    seen = set()
    with Path(path).open(encoding="utf-8-sig", newline="") as handle:
        reader = csv.DictReader(handle)
        required = {"headword", "zipf_frequency", "parts_of_speech", "frequency_tier"}
        if not required.issubset(reader.fieldnames or []):
            raise ValueError("Invalid candidate CSV header")
        for row in reader:
            lemma = row["headword"]
            score = float(row["zipf_frequency"])
            group = tier(score)
            if not FORM.fullmatch(lemma) or lemma in seen or group is None or group != row["frequency_tier"]:
                raise ValueError(f"Invalid or duplicate candidate: {lemma}")
            seen.add(lemma)
            yield lemma, score, group
    if not seen:
        raise ValueError("Candidate CSV is empty")


def import_candidates(database, candidates, wordnet):
    rows = list(read_candidates(candidates))
    if not Path(database).is_file():
        raise FileNotFoundError(database)
    with closing(sqlite3.connect(database)) as conn:
        conn.execute("PRAGMA foreign_keys = ON")
        if conn.execute("PRAGMA user_version").fetchone()[0] != 1:
            raise ValueError("Expected seed schema 1")
        with conn:
            conn.execute("BEGIN IMMEDIATE")
            # Separate tables keep unreviewed words out of the curated entries table.
            conn.execute("""CREATE TABLE IF NOT EXISTS candidate_entries (
                id INTEGER PRIMARY KEY, headword TEXT NOT NULL UNIQUE,
                frequency REAL NOT NULL, frequency_tier TEXT NOT NULL,
                frequency_source TEXT NOT NULL REFERENCES sources(id),
                lexical_source TEXT NOT NULL REFERENCES sources(id)
            )""")
            conn.execute("""CREATE TABLE IF NOT EXISTS candidate_senses (
                id TEXT PRIMARY KEY, entry_id INTEGER NOT NULL REFERENCES candidate_entries(id),
                pos TEXT NOT NULL, definition TEXT NOT NULL, synset_id TEXT NOT NULL,
                source_id TEXT NOT NULL REFERENCES sources(id)
            )""")
            conn.execute("CREATE INDEX IF NOT EXISTS candidate_senses_entry ON candidate_senses(entry_id)")
            conn.execute("CREATE INDEX IF NOT EXISTS candidate_senses_synset ON candidate_senses(synset_id)")
            if not conn.execute("SELECT 1 FROM sources WHERE id=?", (SOURCE,)).fetchone():
                raise ValueError("Run import_wordnet.py first")
            conn.execute("INSERT OR IGNORE INTO sources VALUES (?,?,?,?,?)",
                (FREQUENCY_SOURCE, "wordfreq 3.1.1",
                 "https://github.com/rspeer/wordfreq", "See upstream NOTICE; includes CC-BY-SA-4.0 data",
                 "Robyn Speer and upstream data contributors; https://github.com/rspeer/wordfreq/blob/ca7055b667b6fc43a225ab291cc99799bb760db5/NOTICE.md"))
            existing = {word.casefold() for (word,) in conn.execute(
                "SELECT headword FROM entries WHERE language='en'")}
            existing_ids = {i for (i,) in conn.execute("SELECT id FROM entries")}
            imported, skipped = 0, 0
            # Replace the staging snapshot atomically; no approved data is deleted.
            conn.execute("DELETE FROM candidate_senses")
            conn.execute("DELETE FROM candidate_entries")
            for lemma, score, group in rows:
                if lemma.casefold() in existing:
                    skipped += 1
                    continue
                entry_id = stable_id(lemma, "en")
                if entry_id in existing_ids:
                    raise ValueError(f"ID collision: {lemma}")
                senses = {}
                for word in wordnet.words(lemma):
                    if word.lemma() != lemma or word.pos not in POS:
                        continue
                    for sense in word.senses():
                        synset = sense.synset()
                        definition = synset.definition()
                        if definition and definition.strip():
                            key = f"{SOURCE}:{entry_id}:{sense.id}"
                            senses[key] = (key, entry_id, POS[word.pos], definition, synset.id, SOURCE)
                if not senses:
                    skipped += 1
                    continue
                conn.execute("INSERT INTO candidate_entries VALUES (?,?,?,?,?,?)",
                             (entry_id, lemma, score, group, FREQUENCY_SOURCE, SOURCE))
                conn.executemany("INSERT INTO candidate_senses VALUES (?,?,?,?,?,?)",
                                 sorted(senses.values()))
                imported += 1
            if not imported:
                raise ValueError("No candidates imported; previous staging data preserved")
            if conn.execute("PRAGMA foreign_key_check").fetchall():
                raise ValueError("Foreign key check failed")
            if conn.execute("PRAGMA integrity_check").fetchone()[0] != "ok":
                raise ValueError("Integrity check failed")
            return {
                "candidate_rows": len(rows), "imported": imported, "skipped": skipped,
                "candidate_senses": conn.execute("SELECT COUNT(*) FROM candidate_senses").fetchone()[0],
                "curated_english": len(existing),
                "total_english_dictionary": len(existing) + imported,
                "discovery_pool_unchanged": True,
            }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--database", required=True, type=Path)
    parser.add_argument("--candidates", required=True, type=Path)
    args = parser.parse_args()
    import wn
    wn.config.data_directory = args.database.resolve().parent / "wn-cache"
    print(import_candidates(args.database, args.candidates, wn.Wordnet(SPEC)))


if __name__ == "__main__":
    main()
