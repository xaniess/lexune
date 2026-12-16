"""Experimental vector storage formats; no model or dictionary distribution.

Rows contain normalized sense vectors in canonical SQLite order. Quantization
changes only the retrieval index, not the encoder. These CPU helpers compare
cosine scores; a mobile implementation must independently verify parity.
"""
import numpy as np


def encode_index(vectors, format):
    vectors = np.asarray(vectors, dtype=np.float32)
    if vectors.ndim != 2 or not vectors.size or not np.isfinite(vectors).all():
        raise ValueError("Expected finite nonempty 2-D vectors")
    if format == "float16":
        return vectors.astype(np.float16), None
    if format == "int8":
        # Per-row symmetric quantization keeps weak coordinates usable. The
        # scale is explicit (float32), including a safe scale for zero rows.
        scale = np.maximum(np.max(np.abs(vectors), axis=1), 1e-12) / 127
        packed = np.clip(np.rint(vectors / scale[:, None]), -127, 127).astype(np.int8)
        return packed, scale.astype(np.float32)
    raise ValueError("Unknown storage format")


def storage_bytes(index):
    values, scale = index
    return values.nbytes + (scale.nbytes if scale is not None else 0)


def cosine_scores(index, query, chunk_size=2048):
    values, scale = index
    query = np.asarray(query, dtype=np.float32)
    if query.shape != (values.shape[1],) or not np.isfinite(query).all():
        raise ValueError("Invalid query vector")
    if chunk_size < 1:
        raise ValueError("Invalid chunk size")
    norm = np.linalg.norm(query)
    if norm <= 0:
        return np.zeros(len(values), dtype=np.float32)
    query = query / norm
    result = np.empty(len(values), dtype=np.float32)
    # Bound temporary dequantization memory instead of expanding the full index.
    for start in range(0, len(values), chunk_size):
        end = min(start + chunk_size, len(values))
        block = values[start:end].astype(np.float32)
        if scale is not None:
            block *= scale[start:end, None]
        norms = np.linalg.norm(block, axis=1)
        result[start:end] = (block @ query) / np.maximum(norms, 1e-12)
    return result
