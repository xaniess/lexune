"""Offline reverse-dictionary experiment (development only).

Build the dictionary first. Install sentence-transformers in a separate
environment and provide a pinned Hugging Face model commit. No changes to
the app, corpus or learning state; no query leaves the local process.
"""
import argparse
from contextlib import closing
import json
from pathlib import Path
import re
import sqlite3
import time

MODEL = "sentence-transformers/all-MiniLM-L6-v2"
CASES = [
    ("a quiet sadness about the past", ["nostalgia", "wistfulness", "melancholy", "desiderium"]),
    ("remaining calm in a difficult situation", ["equanimity", "composure", "imperturbability"]),
    ("speaking fluently in a persuasive way", ["eloquence", "eloquent", "articulate"]),
    ("a pleasant smell after rain", ["petrichor"]),
    ("something that lasts only a short time", ["ephemeral", "fugacious", "transient", "fleeting"]),
    ("a person who avoids company", ["recluse", "hermit", "solitary"]),
    ("unable to be expressed in words", ["ineffable", "inexpressible", "indescribable"]),
    ("a tendency to talk too much", ["loquacity", "verbosity", "garrulous", "loquacious"]),
    ("the act of making something less severe", ["mitigation", "mitigate", "alleviation", "palliation"]),
    ("a deep fear of being judged by others", ["social anxiety", "social phobia"]),
]
STOP = set("a an the of to in on for and or is are be being that it with i you your someone something words word about as by".split())

def tokens(value):
    return {w for w in re.findall(r"[^\W\d_]+", value.lower()) if len(w) >= 2 and w not in STOP}

def load_rows(path):
    if not path.is_file():
        raise FileNotFoundError(path)
    with closing(sqlite3.connect(path.resolve().as_uri() + "?mode=ro", uri=True)) as db:
        return db.execute("""
          SELECT e.id,e.headword,s.id,s.definition FROM entries e
          JOIN senses s ON s.entry_id=e.id WHERE e.language='en'
          UNION ALL
          SELECT e.id,e.headword,s.id,s.definition FROM candidate_entries e
          JOIN candidate_senses s ON s.entry_id=e.id
          ORDER BY 1,3
        """).fetchall()

def top_unique(rows, scores, limit=10):
    # One best matching sense per word, stable ties.
    best = {}
    for row, score in zip(rows, scores):
        if not score > 0:
            continue
        entry, word, sense, definition = row
        item = (float(score), word, sense, definition)
        if entry not in best or item[0] > best[entry][0]:
            best[entry] = item
    result = sorted(best.values(), key=lambda x: (-x[0], x[1], x[2]))[:limit]
    return [{"word": word, "sense": sense, "definition": definition, "score": round(score, 5)}
            for score, word, sense, definition in result]

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--database", required=True, type=Path)
    p.add_argument("--output", required=True, type=Path)
    p.add_argument("--revision", required=True, help="40-character model commit SHA")
    p.add_argument("--local-only", action="store_true", help="Use only cached model files")
    p.add_argument("--batch-size", type=int, default=64)
    args = p.parse_args()
    if not re.fullmatch(r"[0-9a-f]{40}", args.revision) or args.batch_size < 1:
        p.error("Provide a full model revision and positive batch size")
    if args.output.suffix.lower() != ".json" or args.output.resolve() == args.database.resolve():
        p.error("Output must be a separate JSON report")
    import numpy as np
    from sentence_transformers import SentenceTransformer
    rows = load_rows(args.database)
    if not rows:
        raise ValueError("Dictionary is empty")
    start = time.perf_counter()
    model = SentenceTransformer(MODEL, revision=args.revision,
                                local_files_only=args.local_only, trust_remote_code=False)
    load_time = time.perf_counter() - start
    start = time.perf_counter()
    # Match the same representation at query and indexing time; headword plus
    # definition supplies context for obscure spellings and polysemy.
    vectors = model.encode([f"{r[1]}: {r[3]}" for r in rows],
                           batch_size=args.batch_size, normalize_embeddings=True,
                           convert_to_numpy=True, show_progress_bar=True)
    index_time = time.perf_counter() - start
    heads = [tokens(r[1]) for r in rows]
    definitions = [h | tokens(r[3]) for h, r in zip(heads, rows)]
    available = {r[1].casefold() for r in rows}
    reports = []
    for query, expected in CASES:
        terms = tokens(query)
        lexical = [4 * len(terms & d) / max(1, len(terms)) + 0.12 * len(terms & h)
                   for h, d in zip(heads, definitions)]
        start = time.perf_counter()
        q = model.encode(query, normalize_embeddings=True, convert_to_numpy=True)
        scores = vectors @ q
        semantic = top_unique(rows, scores)
        elapsed = time.perf_counter() - start
        baseline = top_unique(rows, lexical)
        targets = sorted(set(expected) & available)
        reports.append({
            "query": query, "expected_examples": expected, "available_examples": targets,
            "lexical_top10": baseline, "semantic_top10": semantic,
            "lexical_example_hit": any(x["word"].casefold() in targets for x in baseline) if targets else None,
            "semantic_example_hit": any(x["word"].casefold() in targets for x in semantic) if targets else None,
            "semantic_query_seconds": elapsed,
        })
    report = {"model": MODEL, "revision": args.revision, "sense_count": len(rows),
              "dimensions": int(vectors.shape[1]), "vector_bytes": int(vectors.nbytes),
              "model_load_seconds": load_time, "index_seconds": index_time,
              "cases": reports, "note": "Example hits are incomplete judgments, not precision; manually review all returned senses."}
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    covered = [r for r in reports if r["available_examples"]]
    print({"covered_cases": len(covered), "total_cases": len(reports),
           "lexical_hits": sum(r["lexical_example_hit"] for r in covered),
           "semantic_hits": sum(r["semantic_example_hit"] for r in covered),
           "index_seconds": round(index_time, 2), "output": str(args.output)})

if __name__ == "__main__":
    main()
