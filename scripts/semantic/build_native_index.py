"""Build a private, versioned compact MiniLM index and ranking fixtures.

No generated assets should be committed or uploaded. Use the same dictionary,
pinned reference model, 96-token representation and rank fusion as experiment 003.
"""
import argparse
import hashlib
import json
from pathlib import Path
import sys
import time

import numpy as np
import torch
from sentence_transformers import SentenceTransformer

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lexicon"))
from benchmark_semantics import tokens
from evaluate_retrieval import EVALUATION, MODELS, best_senses, fuse, lexical_scores, rows_for
from quantized_index import encode_index, cosine_scores


def digest(data):
    return hashlib.sha256(data).hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--database", type=Path, required=True)
    p.add_argument("--output", type=Path, required=True)
    args = p.parse_args()
    out = args.output
    out.mkdir(parents=True, exist_ok=True)
    rows = rows_for(args.database)
    if not rows or len({(r[0], r[2]) for r in rows}) != len(rows):
        raise ValueError("Missing or duplicate dictionary rows")
    if any("\t" in r[2] or "\n" in r[2] for r in rows):
        raise ValueError("Invalid sense ID")
    name, revision, _ = MODELS["minilm"]
    torch.set_num_threads(4)
    model = SentenceTransformer(name, revision=revision, device="cpu",
        trust_remote_code=False, model_kwargs={"use_safetensors": True, "attn_implementation": "eager"})
    model.max_seq_length = 96
    model.eval()
    start = time.perf_counter()
    vectors = model.encode([f"{r[1]}: {r[3]}" for r in rows],
                           batch_size=64, normalize_embeddings=True,
                           convert_to_numpy=True, show_progress_bar=False)
    if vectors.shape != (len(rows), 384) or not np.isfinite(vectors).all():
        raise ValueError("Invalid sense embeddings")
    packed, scales = encode_index(vectors, "int8")
    # Row-major int8 followed by separate little-endian float32 scales.
    value_bytes = packed.tobytes(order="C")
    scale_bytes = scales.astype("<f4").tobytes(order="C")
    identity = "".join(f"{r[0]}\t{r[2]}\n" for r in rows).encode()
    manifest = dict(version=1, model=name, revision=revision, sequenceLength=96,
                    dimensions=384, rows=len(rows), databaseSHA256=digest(args.database.read_bytes()),
                    rowSHA256=digest(identity), vectorsSHA256=digest(value_bytes),
                    scalesSHA256=digest(scale_bytes))
    (out / "index.json").write_text(json.dumps(manifest), encoding="utf-8")
    (out / "vectors.int8").write_bytes(value_bytes)
    (out / "scales.f32").write_bytes(scale_bytes)
    available = {r[1].casefold() for r in rows}
    indexed = [(tokens(r[1]), tokens(r[3])) for r in rows]
    encoder_fixtures = json.loads((out / "fixtures.json").read_text(encoding="utf-8"))
    cases = []
    for idx, (query, examples) in enumerate(EVALUATION):
        fixture = encoder_fixtures[idx]
        if fixture["text"] != query:
            raise ValueError("Encoder and retrieval fixtures disagree")
        q = np.asarray(fixture["embedding"], dtype=np.float32)
        lexical = best_senses(rows, lexical_scores(rows, indexed, query))
        semantic = best_senses(rows, vectors @ q)
        compact = best_senses(rows, cosine_scores((packed, scales), q))
        ids = lambda ranked: [rows[i][0] for _, i in ranked[:10]]
        cases.append(dict(query=query, targets=sorted(set(examples) & available),
            embedding=fixture["embedding"], tokenIDs=fixture["tokenIDs"],
            attentionMask=fixture["attentionMask"], lexical=ids(lexical),
            semanticInt8=ids(compact), hybridFloat32=ids(fuse(rows, lexical, semantic)),
            hybridInt8=ids(fuse(rows, lexical, compact))))
    (out / "ranking-fixtures.json").write_text(json.dumps(cases), encoding="utf-8")
    print(json.dumps(dict(rows=len(rows), dimensions=384, cases=len(cases),
          index_bytes=len(value_bytes)+len(scale_bytes),
          index_build_seconds=round(time.perf_counter()-start, 3))))
    

if __name__ == "__main__":
    main()
