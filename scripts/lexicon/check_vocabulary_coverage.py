"""Check the actual generated dictionary against a maintained literary coverage set.

A curated entry is eligible for Discover subject to difficulty. Candidate
entries are searchable only. Never infer membership from WordNet or frequency.
"""
import argparse
from contextlib import closing
import json
from pathlib import Path
import sqlite3

REQUIRED = {
    "acedia", "effuse", "aporia", "irascibility", "hiraeth", "apricity",
    "ineffable", "ineffability", "limerence", "saudade", "petrichor",
    "eldritch", "susurrus", "lacuna", "lugubrious", "enervate",
    "perfidious", "ineluctable", "desuetude", "recondite", "perspicacity",
    "recalcitrant", "mellifluous", "ephemerality", "ataraxia", "eudaimonia",
    "apophasis", "apotheosis", "ennui", "solipsism", "disquietude", "inchoate",
    "penumbra", "fulgurant", "obdurate", "supercilious", "tenebrous",
    "crepuscular", "numinous", "halcyon", "obloquy", "querulous",
    "opprobrium", "synecdoche", "palimpsest",
}
# Modern authored coinages require separate provenance/register review.
WATCH = {"anemoia", "sonder"}


def coverage(db):
    curated = {r[0].casefold() for r in db.execute(
        "SELECT DISTINCT e.headword FROM entries e JOIN senses s ON s.entry_id=e.id WHERE e.language='en' AND length(trim(s.definition))>0")}
    candidate = {r[0].casefold() for r in db.execute(
        "SELECT DISTINCT e.headword FROM candidate_entries e JOIN candidate_senses s ON s.entry_id=e.id WHERE length(trim(s.definition))>0")}
    def status(word):
        return "curated" if word in curated else "dictionary-only" if word in candidate else "missing"
    return {"required": {w: status(w) for w in sorted(REQUIRED)},
            "watch": {w: status(w) for w in sorted(WATCH)}}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--database", required=True, type=Path)
    args = p.parse_args()
    if not args.database.is_file():
        raise FileNotFoundError(args.database)
    with closing(sqlite3.connect(args.database.resolve().as_uri() + "?mode=ro", uri=True)) as db:
        report = coverage(db)
    print(json.dumps(report, indent=2))
    missing = [w for w, status in report["required"].items() if status == "missing"]
    if missing:
        raise SystemExit("Missing required vocabulary: " + ", ".join(missing))


if __name__ == "__main__":
    main()
