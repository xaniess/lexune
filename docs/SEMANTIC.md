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
