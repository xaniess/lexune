# Semantic retrieval experiment

The public editorial baseline is merged. This branch is a development
experiment only; it does not change Explore or bundle models.

Compare the actual lexical scoring formula (default uniqueness 60, no
known-word bias), MiniLM and BGE small, and reciprocal-rank fusion. Models
are pinned to explicit Hugging Face revisions and loaded from safetensors,
without remote model code. Both index headword plus individual definition
and deduplicate results by stable entry ID. BGE uses its short-query retrieval
instruction; MiniLM uses the original query.

The evaluation uses 34 authored example queries, including paraphrases,
rare words, emotional concepts and concepts with potentially absent examples.
Report covered-case Hit@5/10, reciprocal rank at 10, and example recall at 10.
Coverage is reported separately. These examples are not exhaustive relevance
judgments; a result that misses an example may still be appropriate.
The benchmark does not establish an abstention threshold, human relevance,
uniqueness quality or iPhone performance.

Public artifacts contain aggregate metrics and per-case numeric results only.
No raw definitions, SQLite files, embedding vectors or weights are uploaded.

## Next decision gates

1. Inspect measured quality and the uncovered cases; conduct a private/local
   qualitative review of retrieved senses.
2. Benchmark Apple's on-device sentence embeddings on the actual target.
3. Choose a portable model only if its advantage warrants the app footprint.
   Verify model licensing, tokenizer and pooling parity, Core ML conversion,
   quantization accuracy, cancellation, and offline behavior.
4. Apply uniqueness/familiarity only after a relevance gate. Add human
   judgments, difficult negative examples, and discovery diversity metrics.
5. Integrate behind an accurately labeled lexical fallback.

CPU runner latency is not device latency. No mobile runtime or semantic
quality improvement is claimed until measured.


## Literary vocabulary coverage

The previous generated 16,615-entry database was inspected directly.
Acedia and aporia were curated; effuse was dictionary-only; irascibility
was absent. Nine missing literary entries now have independently authored
seed definitions and stable IDs: irascibility, hiraeth, apricity,
ineffability, ephemerality, apophasis, disquietude, penumbra and fulgurant.
The seed expansion follows the existing CC0 corpus convention. Their
difficulty bands are editorial judgments, not measured frequency.
The 45-word required coverage set must have at least one nonempty sense
in either pool; anemoia and sonder are watch-list modern coinages pending
provenance/register review. This is a small regression set, not a claim
that rare-word coverage is complete.

The first benchmark's Python tests and dictionary build passed, but
both model loads failed. The model revisions were corrected to repository
trees verified to contain config.json and model.safetensors; unsafe pickle
fallback remains disabled. Four literary paraphrases were added as
supplementary evaluation queries. A fresh benchmark is required before
making claims about retrieval performance.


## Measured experiment 002

Run [49730008818](https://github.com/xaniess/lexune/actions/runs/49730008818),
commit cb2b9a5, both jobs passed. Identical database SHA-256, 16,624 English
entries, 44,882 senses, 384 dimensions. All 45 required coverage words
present. 27 of 34 cases have at least one expected example in the corpus.

| Engine | Hit@5 | Hit@10 | MRR@10 | Example recall@10 |
| --- | ---: | ---: | ---: | ---: |
| Lexical | 37.04% | 44.44% | .3063 | 31.48% |
| MiniLM semantic | 55.56% | 66.67% | .3822 | 54.94% |
| MiniLM hybrid | 59.26% | 66.67% | .3765 | 58.64% |
| BGE semantic | 55.56% | 62.96% | .3710 | 51.23% |
| BGE hybrid | 55.56% | 59.26% | .3611 | 48.15% |

MiniLM hybrid ranks acedia, effuse, aporia and irascibility at 5, 4, 1 and 2
respectively on the authored paraphrases. MiniLM alone misses acedia and
aporia in its top ten. Preserve lexical retrieval in the hybrid.
MiniLM CPU median query time (encoding, semantic rank and fusion) was
59.5 ms, versus 79.2 ms for BGE on separate CI runners; these are not
controlled mobile latency comparisons.

Choose MiniLM as the provisional portable candidate; no mobile model has
been selected for production. Seven cases lack every expected example:
social anxiety/phobia, schadenfreude, bibliophile/bookworm, caesura,
pretentious/pretension/ostentation, blasphemy/blaspheme and sonder.
These describe coverage gaps in this snapshot, not failed predictions.
Further corpus expansion should be evaluated separately so retrieval
comparisons use the same snapshot.

## Experiment 003: compact indexes

The full float32 sense-vector array is 68,938,752 bytes. A float16 array
would occupy 34,469,376 bytes; row-scaled int8 plus float32 row scales would
occupy 17,414,216 bytes, excluding metadata, model weights and tokenizer.
Compare actual compact-index bytes, top-ten overlap against the float32
hybrid and example metrics over the same 34 queries. Dequantize bounded
blocks, normalize the reconstructed vectors, and test zero/invalid inputs.
No quantized vectors or model assets are published. Index quantization is
not encoder quantization; Core ML conversion and device benchmarks remain
separate gates. The updated workflow runs MiniLM only to isolate this
comparison; BGE remains available as a CLI comparator. Results pending.
