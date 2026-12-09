"""Attach measured wordfreq scores to seed entries without changing IDs or bands."""
import argparse
from contextlib import closing
import math
from pathlib import Path
import sqlite3

from import_candidates import FREQUENCY_SOURCE

def annotate(database, frequency):
    if not Path(database).is_file():
        raise FileNotFoundError(database)
    with closing(sqlite3.connect(database)) as conn:
        conn.execute("PRAGMA foreign_keys=ON")
        with conn:
            conn.execute("BEGIN IMMEDIATE")
            if not conn.execute("SELECT 1 FROM sources WHERE id=?", (FREQUENCY_SOURCE,)).fetchone():
                raise ValueError("Import candidate vocabulary first")
            conn.execute("""CREATE TABLE IF NOT EXISTS entry_frequency_sources (
                entry_id INTEGER PRIMARY KEY REFERENCES entries(id),
                source_id TEXT NOT NULL REFERENCES sources(id)
            )""")
            rows = conn.execute("SELECT id, headword FROM entries WHERE language='en'").fetchall()
            measured = 0
            for entry_id, headword in rows:
                value = float(frequency(headword))
                score = value if math.isfinite(value) and value >= 1 else None
                conn.execute("UPDATE entries SET frequency=? WHERE id=?", (score, entry_id))
                if score is None:
                    conn.execute("DELETE FROM entry_frequency_sources WHERE entry_id=?", (entry_id,))
                else:
                    conn.execute("INSERT OR REPLACE INTO entry_frequency_sources VALUES (?,?)",
                                 (entry_id, FREQUENCY_SOURCE))
                    measured += 1
            return {"seed_frequency_measured": measured, "seed_frequency_unknown": len(rows)-measured}

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--database", required=True, type=Path)
    args = p.parse_args()
    from wordfreq import zipf_frequency
    print(annotate(args.database, lambda w: zipf_frequency(w, "en", wordlist="large")))

if __name__ == "__main__":
    main()
