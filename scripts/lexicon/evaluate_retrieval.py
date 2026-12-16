"""Compare real lexical ranking to offline embeddings on the same sense corpus.

Public reports contain aggregate metrics and authored query IDs, not the
generated database, definitions, frequency values or embedding vectors.
"""
import argparse
from contextlib import closing
import hashlib
import json
import math
from pathlib import Path
import sqlite3
import time

from benchmark_semantics import CASES, tokens

MODELS = {
    "minilm": ("sentence-transformers/all-MiniLM-L6-v2",
               "1110a243fdf4706b3f48f1d95db1a4f5529b4d41", ""),
    "bge": ("BAAI/bge-small-en-v1.5",
            "7902cbadf8af79379fa94871920a50a393e7c62b",
            "Represent this sentence for searching relevant passages: "),
}

# Authored examples are incomplete relevance judgments, not an exhaustive gold set.
# Do not adjust these examples in response to a particular model's results.
EXTRA = [
    ("wanting something you can never have", ["longing", "yearning", "desire", "wistfulness"]),
    ("the feeling of missing something you never experienced", ["anemoia", "nostalgia", "hiraeth"]),
    ("taking pleasure in another person's misfortune", ["schadenfreude"]),
    ("the habit of delaying things you should do", ["procrastination", "procrastinate", "dilatoriness"]),
    ("a person who loves books", ["bibliophile", "bookworm"]),
    ("an unexpected lucky discovery", ["serendipity", "serendipitous"]),
    ("the gradual decline of something once powerful", ["decadence", "decline", "degeneration"]),
    ("a brief pause in the middle of a poem", ["caesura"]),
    ("giving the impression of being important when you are not", ["pretentious", "pretension", "ostentation"]),
    ("the study of where words come from", ["etymology"]),
    ("to deliberately make an idea difficult to understand", ["obfuscate", "obscure"]),
    ("a person who is not easily upset or excited", ["phlegmatic", "stoic", "imperturbable"]),
    ("a deep understanding of another person's feelings", ["empathy", "empathetic"]),
    ("the ability to recover after hardship", ["resilience", "resiliency"]),
    ("a word or phrase with two possible meanings", ["ambiguity", "ambiguous", "equivocation"]),
    ("the act of speaking disrespectfully about sacred things", ["blasphemy", "blaspheme"]),
    ("the warmth of sunlight on a cold winter day", ["apricity"]),
    ("a calmness that comes from accepting uncertainty", ["equanimity", "composure"]),
    ("a sudden awareness that a stranger has an inner life", ["sonder"]),
    ("a person who cannot make decisions", ["indecisive", "vacillating", "irresolute"]),
]
LITERARY = [
    ("a weary indifference to spiritual duties or pursuits", ["acedia"]),
    ("to pour forth or express something freely", ["effuse"]),
    ("a perplexing contradiction or impasse in reasoning", ["aporia"]),
    ("the tendency to become angry very easily", ["irascibility"]),
]
EVALUATION = CASES + EXTRA + LITERARY


def rows_for(path):
    if not path.is_file():
        raise FileNotFoundError(path)
    with closing(sqlite3.connect(path.resolve().as_uri() + "?mode=ro", uri=True)) as db:
        return db.execute("""
          SELECT e.id,e.headword,s.id,s.definition,e.frequency FROM entries e
          JOIN senses s ON s.entry_id=e.id WHERE e.language='en'
          UNION ALL
          SELECT e.id,e.headword,s.id,s.definition,e.frequency FROM candidate_entries e
          JOIN candidate_senses s ON s.entry_id=e.id
          ORDER BY 1,3
        """).fetchall()


def rarity(frequency):
    if frequency is None or not math.isfinite(frequency) or frequency <= 0:
        return 0.5
    return min(1, max(0, (5-frequency)/4))


def lexical_scores(rows, indexed, query, uniqueness=60):
    terms = tokens(query)
    for row, (head, definition) in zip(rows, indexed):
        overlap = len(terms & (head | definition))
        if not overlap:
            yield 0.0
            continue
        yield (4 * overlap / len(terms) + 0.12 * len(terms & head)
               + (uniqueness/100 - 0.5) * 0.4 * (rarity(row[4]) - 0.5))


def best_senses(rows, scores, limit=100):
    """Group by stable entry ID, retaining its best scoring sense."""
    best = {}
    for idx, score in enumerate(scores):
        score = float(score)
        if not math.isfinite(score) or score <= 0:
            continue
        entry = rows[idx][0]
        old = best.get(entry)
        if old is None or score > old[0] or (score == old[0] and rows[idx][2] < rows[old[1]][2]):
            best[entry] = (score, idx)
    return sorted(best.values(), key=lambda item: (-item[0], rows[item[1]][1],
                                                   rows[item[1]][0]))[:limit]


def fuse(rows, lexical, semantic, k=60):
    # Rank fusion, not a comparison of incompatible score scales.
    # A strong lexical or semantic result may enter independently.
    scores, indices = {}, {}
    for weight, ranked in ((1.0, lexical), (1.0, semantic)):
        for rank, (_, idx) in enumerate(ranked, 1):
            entry = rows[idx][0]
            scores[entry] = scores.get(entry, 0.0) + weight/(k + rank)
            indices.setdefault(entry, idx)
    # The semantic winner supplies the sense when both engines find the word.
    for _, idx in semantic:
        indices[rows[idx][0]] = idx
    return sorted(((score, indices[entry]) for entry, score in scores.items()),
                  key=lambda item: (-item[0], rows[item[1]][1], rows[item[1]][0]))


def metrics(rows, ranked, targets):
    words = [rows[idx][1].casefold() for _, idx in ranked[:10]]
    ranks = [rank for rank, word in enumerate(words, 1) if word in targets]
    return {"hit5": bool(ranks and ranks[0] <= 5),
            "hit10": bool(ranks), "rr10": 1/ranks[0] if ranks else 0,
            "example_recall10": len(set(words) & targets)/len(targets)}


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--database", type=Path, required=True)
    p.add_argument("--model", choices=MODELS, required=True)
    p.add_argument("--summary", type=Path, required=True)
    p.add_argument("--batch-size", type=int, default=64)
    p.add_argument("--threads", type=int, default=4)
    p.add_argument("--local-only", action="store_true")
    p.add_argument("--compare-storage", action="store_true", help="Compare compact indexes against float32")
    args = p.parse_args()
    if args.batch_size < 1 or args.threads < 1:
        p.error("Positive batch size and thread count required")
    if args.summary.resolve() == args.database.resolve():
        p.error("Report must not overwrite database")
    import numpy as np
    import torch
    from sentence_transformers import SentenceTransformer
    torch.set_num_threads(args.threads)
    rows = rows_for(args.database)
    if not rows:
        raise ValueError("Empty dictionary")
    available = {r[1].casefold() for r in rows}
    indexed = [(tokens(r[1]), tokens(r[3])) for r in rows]
    name, revision, instruction = MODELS[args.model]
    start = time.perf_counter()
    model = SentenceTransformer(name, revision=revision, device="cpu",
        local_files_only=args.local_only, trust_remote_code=False,
        model_kwargs={"use_safetensors": True})
    load_seconds = time.perf_counter()-start
    model.max_seq_length = 96
    start = time.perf_counter()
    vectors = model.encode([f"{r[1]}: {r[3]}" for r in rows],
        batch_size=args.batch_size, normalize_embeddings=True,
        convert_to_numpy=True, show_progress_bar=False)
    index_seconds = time.perf_counter()-start
    if not np.isfinite(vectors).all():
        raise ValueError("Nonfinite embeddings")
    cases, times = [], []
    compact = {}
    if args.compare_storage:
        from quantized_index import encode_index, cosine_scores, storage_bytes
        compact = {fmt: encode_index(vectors, fmt) for fmt in ("float16", "int8")}
    for case_id, (query, examples) in enumerate(EVALUATION, 1):
        targets = {e.casefold() for e in examples} & available
        lexical = best_senses(rows, lexical_scores(rows, indexed, query))
        start = time.perf_counter()
        query_vector = model.encode(instruction + query, normalize_embeddings=True,
                                   convert_to_numpy=True, show_progress_bar=False)
        semantic = best_senses(rows, vectors @ query_vector)
        hybrid = fuse(rows, lexical, semantic)
        times.append(time.perf_counter()-start)
        result = {"case": case_id, "covered": bool(targets)}
        if targets:
            for label, ranked in (("lexical", lexical), ("semantic", semantic), ("hybrid", hybrid)):
                result[label] = metrics(rows, ranked, targets)
        if compact:
            result["storage"] = {}
            original_ids = {rows[idx][0] for _, idx in hybrid[:10]}
            for fmt, index in compact.items():
                start = time.perf_counter()
                ranked = fuse(rows, lexical, best_senses(rows, cosine_scores(index, query_vector)))
                elapsed = time.perf_counter() - start
                ids = {rows[idx][0] for _, idx in ranked[:10]}
                result["storage"][fmt] = {
                    "top10_overlap": len(ids & original_ids) / max(1, len(original_ids)),
                    "retrieval_seconds_cpu": elapsed,
                    "metrics": metrics(rows, ranked, targets) if targets else None,
                }
        cases.append(result)
    covered = [case for case in cases if case["covered"]]
    if not covered:
        raise ValueError("No benchmark examples covered")
    summary = {
        "model": name, "revision": revision, "max_sequence_length": model.max_seq_length,
        "database_sha256": hashlib.sha256(args.database.read_bytes()).hexdigest(),
        "entries": len(available), "senses": len(rows), "dimensions": int(vectors.shape[1]),
        "float32_vector_bytes": int(vectors.nbytes),
        "estimated_float16_vector_bytes": int(vectors.size*2),
        "load_seconds": round(load_seconds, 3), "index_seconds": round(index_seconds, 3),
        "median_query_seconds_cpu": round(float(np.median(times)), 4),
        "covered_cases": len(covered), "total_cases": len(cases),
        "metrics": {label: {key: round(sum(case[label][key] for case in covered)/len(covered), 4)
                            for key in ("hit5", "hit10", "rr10", "example_recall10")}
                    for label in ("lexical", "semantic", "hybrid")},
        "cases": cases,
        "limitations": "Incomplete authored examples, not exhaustive relevance or precision. Uncovered cases excluded from hit metrics. CPU development timings are not iPhone timings."
    }
    if compact:
        summary["storage_comparison"] = {
            fmt: {
                "bytes": storage_bytes(index),
                "mean_top10_overlap": round(sum(c["storage"][fmt]["top10_overlap"] for c in cases)/len(cases), 4),
                "median_retrieval_seconds_cpu": round(float(np.median([c["storage"][fmt]["retrieval_seconds_cpu"] for c in cases])), 4),
                "metrics": {key: round(sum(c["storage"][fmt]["metrics"][key] for c in covered)/len(covered), 4)
                            for key in ("hit5", "hit10", "rr10", "example_recall10")},
            } for fmt, index in compact.items()
        }
    args.summary.parent.mkdir(parents=True, exist_ok=True)
    args.summary.write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
    print(json.dumps({key: value for key, value in summary.items() if key != "cases"}, indent=2))


if __name__ == "__main__":
    main()
