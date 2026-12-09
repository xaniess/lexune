"""Create a reviewable English vocabulary expansion shortlist.

Use the local OEWN 2025 cache and wordfreq 3.1.1. Never change the live seed
corpus or database. Frequency is a usage signal, not a validated difficulty
rating. Generated CSV is a private development artifact.
"""
import argparse
import csv
from collections import Counter, defaultdict
from contextlib import closing
import math
from pathlib import Path
import re
import sqlite3

from import_wordnet import SPEC, POS

TIERS = ("uncommon", "moderate", "frequent")
FORM = re.compile(r"[a-z]{3,32}")


def tier(score):
    if not math.isfinite(score) or not 2 <= score < 5:
        return None
    return TIERS[int(score) - 2]


def select(words, seed, frequency, per_tier=4000):
    if per_tier < 1:
        raise ValueError("per_tier must be positive")
    existing = {word.casefold() for word in seed}
    grouped = defaultdict(set)
    for word in words:
        lemma = word.lemma()
        if word.pos in POS and FORM.fullmatch(lemma) and lemma.casefold() not in existing:
            grouped[lemma].add(POS[word.pos])
    buckets = defaultdict(list)
    for lemma, parts in sorted(grouped.items()):
        score = frequency(lemma)
        group = tier(score)
        if group is not None:
            buckets[group].append((lemma, score, ",".join(sorted(parts)), group))
    result = []
    for group in TIERS:
        # Prefer the more frequently used candidates within each tier.
        result.extend(sorted(buckets[group], key=lambda row: (-row[1], row[0]))[:per_tier])
    return result, {group: len(buckets[group]) for group in TIERS}


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--database", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--per-tier", type=int, default=4000)
    args = parser.parse_args()
    if args.per_tier < 1:
        parser.error("--per-tier must be positive")
    if not args.database.is_file():
        parser.error("Generate the seed database first")
    if args.output.suffix.lower() != ".csv" or args.output.resolve() == args.database.resolve():
        parser.error("Output must be a separate CSV file")

    import wn
    from wordfreq import zipf_frequency

    wn.config.data_directory = args.database.resolve().parent / "wn-cache"
    net = wn.Wordnet(SPEC)
    with closing(sqlite3.connect(args.database)) as conn:
        seed = [row[0] for row in conn.execute("SELECT headword FROM entries WHERE language='en'")]
    rows, available = select(net.words(), seed, lambda w: zipf_frequency(w, "en", wordlist="large"), args.per_tier)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("w", encoding="utf-8", newline="") as handle:
        writer = csv.writer(handle)
        writer.writerow(["headword", "zipf_frequency", "parts_of_speech", "frequency_tier"])
        writer.writerows(rows)
    print({"eligible_by_tier": available, "selected_by_tier": dict(Counter(r[3] for r in rows)),
           "new_candidates": len(rows), "output": str(args.output)})


if __name__ == "__main__":
    main()
