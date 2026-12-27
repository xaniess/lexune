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


## Measured experiment 003

[Run 49730790208](https://github.com/xaniess/lexune/actions/runs/49730790208)
passed, including both compact-index tests. On the same corpus and 34 queries,
float16 (34,469,376 bytes) and int8 (17,414,216 bytes including row scales)
both matched the float32 hybrid top-ten result sets for every query. Hit@5,
Hit@10, MRR and example recall were unchanged. Int8 reduces index storage
by 74.74%, excluding the encoder and other metadata. The two measured CPU
retrieval medians were 92.9 ms and 56.6 ms, respectively (not device timings).
Use int8 as the provisional vector representation; do not assume identical
rankings outside this evaluation.

## Experiment 004: native encoder feasibility

Convert the pinned MiniLM checkpoint using Apple's Core ML tools, with
fixed 96-token input IDs and attention mask, attention-mask mean pooling,
384-dimensional L2-normalized output, and float16 model compute. The isolated
conversion environment pins its own torch/transformers versions for converter
compatibility. Compare against SentenceTransformer with the same weights,
check token IDs and masks before conversion, and validate the converted
model in native Swift on macOS with pretokenized fixtures.

The 42 fixtures include all 34 authored queries, examples of diacritics,
non-Latin text, punctuation, whitespace, empty text and truncation.
The native parity threshold is minimum cosine >= .9995, max absolute
coordinate error <= .02 and max norm error <= .01. These are provisional
engineering thresholds, not a claim of retrieval equivalence.
The workflow publishes numeric metrics only. Model package, weights,
tokenizer vocabulary, fixtures and dictionary stay on the ephemeral runner.

Upstream model card: https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2
(identified as Apache 2.0; preserve complete upstream notices before
distribution). Conversion targets iOS 17, but the native test runs on macOS
CPU only. A native WordPiece tokenizer, iOS runtime and memory checks, compact
index loading, and end-to-end retrieval parity still need validation.

The semantic branch also requests an independent full iOS preflight to verify
the nine new curated entries, stable generated seed output, 45-word coverage,
and existing UI regression tests. No runtime semantic feature is enabled.


## Experiment 004 results and follow-up

[Core ML run 49732396318](https://github.com/xaniess/lexune/actions/runs/49732396318):
conversion and reference pooling/token parity passed across 42 fixtures.
Minimum reference cosine 0.999999821; float16 package 44,964,368 bytes.
Swift compilation passed, but the native inference probe failed with
invalidPrediction before reporting numerical parity. The cause has not
yet been isolated. Do not claim native encoder readiness.

[iOS preflight 49732400846](https://github.com/xaniess/lexune/actions/runs/49732400846)
passed the 222 Swift unit tests, both selected UI tests, corpus regeneration
and 45-word coverage, and credential scan (no findings in fetched refs).
This validates literary additions but not the experimental semantic runtime.

Experiment 005 compares float16 and float32 model computation separately
with improved output diagnostics, retaining the original numerical gates.
A native uncased WordPiece tokenizer and fixture probe now test normalization,
punctuation, accents, special tokens, unknown words and truncation against
the pinned Python reference. The 50 fixtures are finite tests, not a proof
of full Unicode equivalence. Four additional XCTest methods cover synthetic
vocabulary cases. Only numeric metrics are uploaded. Native tokenization
and inference still require a successful test run, followed by end-to-end
retrieval and iOS-device validation. Explore remains lexical-only.


## Experiment 005 results and precision isolation

[Run 49753355200](https://github.com/xaniess/lexune/actions/runs/49753355200)
was red overall because the float16 inference job failed. Both jobs passed
all 50 native WordPiece token-ID and mask comparisons. Float32 native Core
ML inference passed: minimum cosine 0.99999999999803979, maximum absolute
coordinate error 4.2840838432312012e-07, package 89,839,547 bytes.
The float16 package (44,964,368 bytes) converted successfully but returned
384 nonfinite coordinates for fixture 1. The tokenizer is not implicated by
these results. The native inference probe itself still uses the reference
token IDs; complete native-text-to-ranking integration is untested.

Experiment 006 isolates a plausible cause: BERT constructs a float32
minimum-value additive attention bias, which may overflow in the float16
conversion. The new experimental encoder directly calls BERT's embeddings
and encoder stack using a finite -10000 bias for padded positions and zero
for valid positions. The existing Python reference checks must pass before
conversion, and all original Swift parity thresholds remain unchanged.
The float32 original-mask job serves as a known-good control. This is a
hypothesis, not a confirmed root cause. If float16 remains nonfinite, retain
the verified float32 path for integration experiments and independently
evaluate mixed precision or weight-only compression. Do not ship the failed
float16 model or silently relax the gates. No runtime integration or public
model assets are added by this experiment.


## Measured experiment 006

[Run 49885662564](https://github.com/xaniess/lexune/actions/runs/49885662564)
passed the finite-mask FP16 job: exact tokenizer matches 50/50, minimum
native/reference cosine 0.9999432081, max absolute coordinate error
0.0016869865, max norm error 0.0003695247, 44,964,420-byte package.
Warm median prediction was 22.7165 ms on macOS CPU only, versus 55.5985 ms
in the previous FP32 experiment (separate runners). This supports the
finite-bias hypothesis. The FP32 control failed before conversion due to
Bash 3.2 treating the empty optional-argument array as unbound, not a
numerical failure. The previously verified FP32 result remains valid.

## Experiment 007: native end-to-end retrieval

Keep the finite FP16 encoder and int8 index as provisional choices.
Build a private versioned index from the same generated English dictionary
using the pinned 96-token MiniLM reference. Bind the index to the database
SHA-256, ordered stable (entry ID, sense ID) identity, vector and scale hashes.
Native code memory-maps packed bytes, validates scales, precomputes int8
row norms, and computes bounded-memory cosine scores; positive per-row
scales cancel in cosine similarity. The reusable development pipeline
loads the native WordPiece vocabulary and compiled Core ML encoder,
ranks semantic senses, calls the real lexical ranker and applies the same
equal-weight reciprocal-rank fusion (k=60, top 100 per engine). Semantic
sense wins for a shared entry ID.

On all 34 authored queries, compare native tokens and embeddings, lexical
top-ten overlap, semantic int8 overlap, and final hybrid top-ten overlap
against fresh Python references (both compact and float32). Predeclared
migration gates: 34 exact native tokenizations, minimum cosine >= .9995,
mean lexical overlap >= .98, mean hybrid float32 overlap >= .95,
minimum per-case hybrid float32 overlap >= .8, and no more than one
covered-case Hit@10 loss relative to the float32 reference. Report separate
encoding and ranking latencies, including first query, and covered-case
example metrics. These gates are engineering parity checks, not human
relevance judgments. Synthetic native checks exercise cosine, malformed
inputs, sense grouping and fusion. The FP32 shell control is repaired.

Do not bundle or upload the model, vocabulary, database, packed vectors,
scales or private fixtures. The workflow publishes only numeric reports.
The existing shipping Explore view is intentionally unchanged; before
activation independently validate qualitative relevance/abstention,
cancellation and resource behavior, physical iPhone latency and memory,
offline distribution/license notices and clearly labeled lexical fallback.


## Measured experiment 007

[Run 50272119089](https://github.com/xaniess/lexune/actions/runs/50272119089):
the FP16 job passed all 34 native-text tokenizer and hybrid retrieval gates.
The FP32 control job was cancelled, so the entire workflow was not green.
The FP16/int8 native and Python float32 hybrid results had 99.4118% mean top-ten
overlap and 90% minimum overlap. The native and reference hybrid covered-case
Hit@5 (59.26%), Hit@10 (66.67%), MRR@10 (.3765) and example recall were unchanged.
Minimum embedding cosine was .99998414. Median warm native query was 617.83 ms:
27.59 ms encoder and 589.65 ms combined ranking on macOS CPU. Optimize indexing
and lexical scoring before interpreting these timings as phone responsiveness.

## Experiment 008: optimized lexical index and private iOS preview

Cache an inverted token index once alongside the compact semantic index.
Each posting packs the stable row offset and one headword flag, preserving
the established lexical score, sense tie-break, and entry order. Compare
each of the 34 exact native lexical top-100 sense/entry lists to the old
full-scan Swift implementation, with unchanged hybrid gates and separate
semantic, indexed lexical, and baseline lexical timings. Do not infer a
speedup before CI reports it.

A serialized search actor now connects the actual Explore view to the
optional private semantic resources generated with
`bash scripts/semantic/prepare_app_semantic.sh`. The iOS preflight on this
experiment branch builds those assets against the same generated dictionary,
validates the native retrieval probe, and exercises an actual phrase search
and preference change in the app. It separately exercises forced lexical
fallback via the debug UI suite. Exact word lookup bypasses the model.
Missing/invalid model or index assets and failed predictions degrade to
lexical ranking with an accurate method label. Cancellation is propagated
through the actor and checked by indexing and scoring loops. Assets, reference
vectors and evaluation fixtures are gitignored and only numeric benchmark
reports and visual review attachments are uploaded. No public binary or
model distribution is enabled.

The UI is an explicitly labeled semantic preview. Relevance/abstention,
rarity-aware semantic reranking, device performance/memory and license
notices remain release decisions. The existing model uses CPU-only
inference until measured device parity justifies a different compute unit.

## Distribution review (2026-12-27)

The pinned model's Apache 2.0 grant and underlying MIT notices are recorded
alongside the full WordNet and wordfreq data notices. The Core ML package and
tokenizer retain upstream terms; the generated dictionary-derived index is
licensed CC BY-SA 4.0 for Lexūne's own applicable rights, preserving original
constituent licenses. The public preview's unencrypted IPA can be published
only after the integrated preflight and package/notice validation pass.
This supersedes the earlier experiments' no-public-assets decision for that
specific distribution path, not for App Store release or other model/data
revisions. See PUBLICATION.md and LegalResources/ATTRIBUTIONS.txt.
