"""Enrich the seed lexicon using the Wn library and Open English WordNet 2025.

Keep discovery entries unchanged. Only exact matching English lemmas get new
senses and links. Run this against the generated development database.
"""
import argparse
from collections import defaultdict
from contextlib import closing
from itertools import combinations
from pathlib import Path
import sqlite3

SOURCE = "oewn-2025"
SPEC = "oewn:2025"
POS = {"n": "n", "v": "v", "a": "adj", "s": "adj", "r": "adv"}


def enrich(database, wordnet):
    path = Path(database)
    if not path.is_file():
        raise FileNotFoundError(path)
    with closing(sqlite3.connect(path)) as conn:
        conn.execute("PRAGMA foreign_keys = ON")
        if conn.execute("PRAGMA user_version").fetchone()[0] != 1:
            raise ValueError("Expected lexune schema version 1")
        with conn:
            conn.execute(
                "INSERT INTO sources VALUES (?,?,?,?,?) ON CONFLICT(id) DO NOTHING",
                (SOURCE, "Open English WordNet 2025",
                 "https://en-word.net/downloads", "CC-BY-4.0",
                 "Open English WordNet contributors; derived from Princeton WordNet. "
                 "See https://github.com/globalwordnet/english-wordnet and "
                 "https://creativecommons.org/licenses/by/4.0/"))
            entries = conn.execute(
                "SELECT id, headword FROM entries WHERE language='en' ORDER BY id"
            ).fetchall()
            groups = defaultdict(set)
            matched = set()
            for entry_id, headword in entries:
                for word in wordnet.words(headword):
                    if word.lemma().casefold() != headword.casefold() or word.pos not in POS:
                        continue
                    for sense in word.senses():
                        synset = sense.synset()
                        definition = synset.definition()
                        if not definition or not definition.strip():
                            continue
                        source_key = sense.id
                        sense_id = f"{SOURCE}:{entry_id}:{source_key}"
                        conn.execute(
                            "INSERT INTO senses VALUES (?,?,?,?,?,?) "
                            "ON CONFLICT(id) DO UPDATE SET definition=excluded.definition",
                            (sense_id, entry_id, POS[word.pos], definition, SOURCE, source_key))
                        groups[synset.id].add((entry_id, sense_id))
                        matched.add(entry_id)
            # Synonyms are sense-specific, never blanket relationships between
            # every meaning of two words. Only link imported members of a synset.
            for members in groups.values():
                for (left_entry, left), (right_entry, right) in combinations(sorted(members), 2):
                    if left_entry == right_entry:
                        continue
                    conn.executemany(
                        "INSERT OR IGNORE INTO relationships VALUES (?,?,?,?)",
                        [(left, right, "synonym", SOURCE), (right, left, "synonym", SOURCE)])
            if not matched:
                raise ValueError("No matching English lemmas; check the WordNet resource")
            if conn.execute("PRAGMA foreign_key_check").fetchall():
                raise ValueError("Foreign key check failed")
            senses = conn.execute("SELECT COUNT(*) FROM senses WHERE source_id=?", (SOURCE,)).fetchone()[0]
            links = conn.execute("SELECT COUNT(*) FROM relationships WHERE source_id=?", (SOURCE,)).fetchone()[0]
            return {"matched_entries": len(matched), "english_seed_entries": len(entries),
                    "wordnet_senses": senses, "directed_synonym_links": links}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--database", type=Path, required=True)
    parser.add_argument("--download", action="store_true",
                        help="Explicitly download the pinned OEWN release into the local cache")
    args = parser.parse_args()
    import wn
    wn.config.data_directory = args.database.resolve().parent / "wn-cache"
    if args.download:
        wn.download(SPEC)
    print(enrich(args.database, wn.Wordnet(SPEC)))


if __name__ == "__main__":
    main()
