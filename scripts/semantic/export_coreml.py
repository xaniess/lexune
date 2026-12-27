"""Development-only MiniLM conversion and parity fixtures.

No generated model, dictionary, embeddings or tokenizer files are uploaded.
The Swift probe consumes local fixtures on the same ephemeral macOS runner.
"""
import argparse
import json
from pathlib import Path
import time

import coremltools as ct
import numpy as np
import torch
from torch import nn
from sentence_transformers import SentenceTransformer
from transformers import AutoTokenizer

import sys
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "lexicon"))
from evaluate_retrieval import EVALUATION, MODELS

LENGTH = 96
DIMENSIONS = 384


class Encoder(nn.Module):
    def __init__(self, backbone, finite_attention_mask=False):
        super().__init__()
        self.backbone = backbone
        self.finite_attention_mask = finite_attention_mask

    def forward(self, input_ids, attention_mask):
        ids = input_ids.to(torch.long)
        mask = attention_mask.to(torch.long)
        if self.finite_attention_mask:
            # BERT's ordinary float32 mask uses the minimum representable
            # float32 value. Casting that sentinel to float16 can overflow.
            # Construct the additive attention bias directly with a finite,
            # half-representable constant instead. Valid keys get zero bias.
            embedded = self.backbone.embeddings(input_ids=ids,
                                                token_type_ids=torch.zeros_like(ids))
            bias = (1.0 - mask[:, None, None, :].to(embedded.dtype)) * -10000.0
            hidden = self.backbone.encoder(
                embedded, attention_mask=bias,
                head_mask=[None] * self.backbone.config.num_hidden_layers,
                return_dict=False)[0]
        else:
            hidden = self.backbone(input_ids=ids, attention_mask=mask,
                                   token_type_ids=torch.zeros_like(ids),
                                   return_dict=False)[0]
        weights = mask.unsqueeze(-1).to(hidden.dtype)
        pooled = (hidden * weights).sum(dim=1) / weights.sum(dim=1).clamp(min=1)
        return torch.nn.functional.normalize(pooled, p=2, dim=1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--precision", choices=("float16", "float32"), default="float16")
    parser.add_argument("--finite-attention-mask", action="store_true")
    args = parser.parse_args()
    out = args.output
    out.mkdir(parents=True, exist_ok=True)
    name, revision, _ = MODELS["minilm"]
    torch.set_num_threads(4)
    reference = SentenceTransformer(name, revision=revision, device="cpu",
        trust_remote_code=False,
        model_kwargs={"use_safetensors": True, "attn_implementation": "eager"})
    reference.max_seq_length = LENGTH
    reference.eval()
    tokenizer = AutoTokenizer.from_pretrained(name, revision=revision,
        trust_remote_code=False, use_fast=True)
    encoder = Encoder(reference[0].auto_model,
                      finite_attention_mask=args.finite_attention_mask).eval()
    texts = [query for query, _ in EVALUATION] + [
        "acedia: spiritual listlessness and apathy",
        "aporia: an impasse in reasoning",
        "Élan, naïveté, and déjà vu",
        "a feeling — neither joy nor sadness",
        "  A QUIET feeling\t of longing.  ",
        "",
        "a " * 140 + "truncated",
        "東京 and the sound of rain",
        "irascibility, effuse; aporia!",
        "coöperate — re-enter / 123.45",
        "don’t confuse a word with its meaning",
        "a\u00a0word\u200bwithout\u0000noise",
        "[CLS] [MASK] [SEP] [UNK] [PAD]",
        "🦋 a fleeting moment",
        "İstanbul and the café",
        "x" * 101,
    ]
    fixtures = []
    worst_reference_cosine = 1.0
    examples = []
    with torch.no_grad():
        for original in texts:
            text = original.strip()
            expected = reference.encode([text], normalize_embeddings=True,
                                        convert_to_numpy=True)[0]
            # Compare independently loaded tokenizer against the one used by
            # SentenceTransformer. Fixed right padding must not change tokens.
            variable = reference.tokenize([text])
            fixed = tokenizer(text, max_length=LENGTH, truncation=True,
                              padding="max_length", return_tensors="pt")
            ids = fixed["input_ids"].to(torch.int32)
            mask = fixed["attention_mask"].to(torch.int32)
            active = int(mask.sum().item())
            if ids[0, :active].tolist() != variable["input_ids"][0].tolist():
                raise ValueError("Reference tokenizer mismatch")
            if mask[0, :active].tolist() != variable["attention_mask"][0].tolist():
                raise ValueError("Reference attention mask mismatch")
            actual = encoder(ids, mask).numpy()[0]
            if actual.shape != (DIMENSIONS,) or not np.isfinite(actual).all():
                raise ValueError("Invalid encoder output")
            similarity = float(np.dot(actual, expected))
            worst_reference_cosine = min(worst_reference_cosine, similarity)
            if similarity < 0.99999 or np.max(np.abs(actual - expected)) > 0.0005:
                raise ValueError("Pooling or encoder parity failed")
            fixtures.append({"text": original, "tokenIDs": ids[0].tolist(),
                             "attentionMask": mask[0].tolist(),
                             "embedding": expected.tolist()})
            examples.append((ids, mask))
        # Trace on fixed shapes; evaluate a different input after tracing.
        traced = torch.jit.trace(encoder, examples[0], strict=True)
        for ids, mask in (examples[1], examples[-2], examples[-1]):
            torch.testing.assert_close(traced(ids, mask), encoder(ids, mask),
                                       atol=0.0005, rtol=0.001)
    start = time.perf_counter()
    converted = ct.convert(
        traced, source="pytorch", convert_to="mlprogram",
        minimum_deployment_target=ct.target.iOS17,
        inputs=[ct.TensorType(name="input_ids", shape=(1, LENGTH), dtype=np.int32),
                ct.TensorType(name="attention_mask", shape=(1, LENGTH), dtype=np.int32)],
        outputs=[ct.TensorType(name="embedding", dtype=np.float32)],
        compute_precision=ct.precision.FLOAT16 if args.precision == "float16" else ct.precision.FLOAT32,
        compute_units=ct.ComputeUnit.CPU_ONLY)
    model_path = out / "MiniLM.mlpackage"
    converted.author = "Sentence Transformers contributors; conversion by lūtera"
    converted.license = "Apache-2.0; see upstream model card and license"
    converted.short_description = "Modified by lūtera: 96-token MiniLM mean-pooled normalized Core ML sentence encoder"
    converted.save(str(model_path))
    model_bytes = sum(p.stat().st_size for p in model_path.rglob("*") if p.is_file())
    (out / "fixtures.json").write_text(json.dumps(fixtures), encoding="utf-8")
    # WordPiece vocabulary is kept local for the later native tokenizer probe.
    (out / "vocabulary.json").write_text(json.dumps(tokenizer.get_vocab()), encoding="utf-8")
    summary = {"model": name, "revision": revision, "sequence_length": LENGTH,
               "dimensions": DIMENSIONS, "fixtures": len(fixtures),
               "reference_min_cosine": worst_reference_cosine,
               "package_bytes": model_bytes, "compute_precision": args.precision,
               "attention_mask_mode": "finite-minus-10000" if args.finite_attention_mask else "original",
               "conversion_seconds": round(time.perf_counter() - start, 3)}
    (out / "conversion-metrics.json").write_text(json.dumps(summary, indent=2)+"\n", encoding="utf-8")
    print(json.dumps(summary, indent=2))


if __name__ == "__main__":
    main()
