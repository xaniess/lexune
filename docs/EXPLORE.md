# Explore — categories and reverse dictionary

Status: approved feature direction; implementation pending. Replaces the
user-facing Lexicon tab, not the lexical database. Keep Discover, Explore,
Practice and Settings as the four destinations.

## Experience

Explore is for intentional discovery. Discover remains a low-friction passive
feed. Explore opens on a white editorial index with a native searchable field:
"A word, a feeling, a thought..." and a small set of general categories. Use
crimson #8A0001 for active selections and native Liquid Glass for navigation,
not reading cards. No decorative imagery or numbered tiles.

Initial categories (proposed, not exhaustive): emotions and feelings,
love and relationships, intellect and ideas, personality and character,
nature and beauty, time and memory, philosophy and existence,
communication and expression, literature and poetry, ambition and growth,
professional language, rare and unusual words. Categories can overlap.
Difficulty, frequency, register, and part of speech are separate facets;
"rare" uses frequency evidence and is not a semantic emotion tag.

One input supports three intents:
- Word: exact and prefix matches; preserve definitions, pronunciation,
  source labels, senses and related-word navigation.
- Category: search names, aliases and descriptions of built-in categories;
  allow an arbitrary phrase as an on-demand category even when no predefined
  category matches. A dynamic category is a saved local search, not a new
  claim that the database contains a curated taxonomy for that topic.
- Meaning: accept a sentence, feeling or description; return ranked words
  whose individual senses match the intent. Offer a list and a swipeable
  word view with the matched definition and source. A "Save as category"
  action preserves the query locally and makes it reusable. Distinguish
  curated category, saved query, and exact lookup results.

Example queries (illustrative expectations, not measured results):
- "wanting something you can never have": longing, yearning, desire, wistfulness
- "a quiet sadness about the past": nostalgia, melancholy, wistfulness
- "someone who speaks clearly and persuasively": eloquent, articulate
- "the feeling of being calm under pressure": composure, equanimity
- "words about music": topic search; rank relevant meanings rather than literal title matches

Show subtle differences with the actual matched sense. Never manufacture a
definition or present related but distinct words as interchangeable. If a
concept has no good one-word equivalent, report that and show approximate
matches; do not invent a word. A sample word may not exist in the currently
bundled 13,615 English headwords.

## Retrieval and data

Reuse the existing read-only SQLite dictionary and stable IDs. Candidate
entries may be explored by category or meaning, but remain excluded from
automatic widgets, notifications and FSRS until separately approved. A saved
query does not change the user's difficulty or learning state. Future
"learn this word" support for dictionary-only entries needs a tested
promotion/persistence path, not a hidden difficulty assignment.

1. Build a unified English sense projection (seed definitions, OEWN senses
   for curated and candidate entries) with stable entry/sense IDs and source
   attribution. Preserve OEWN synset IDs across both pools in a versioned
   build migration; do not infer synonyms by comparing headwords.
2. Baseline lexical retrieval: exact/prefix headword, category aliases,
   SQLite FTS5 over headword/definition/tag text if supported by the target
   SDK; probe on device and use a safe token-ranking fallback. Bind SQL
   parameters and escape FTS syntax; bound query/result sizes. Add curated
   category descriptions, reviewed tags and WordNet semantic relations.
   Tags are sense-specific where appropriate and carry provenance.
3. Semantic retrieval: benchmark Apple's NaturalLanguage
   NLEmbedding.sentenceEmbedding(for: .english) on device, including model
   availability in airplane mode, vector dimension/revision, latency and
   memory. Index and query vectors must use the identical model/revision.
   If quality or availability is inadequate, evaluate a pinned small
   sentence embedding model (e.g. all-MiniLM-L6-v2) via Core ML with identical
   tokenizer, pooling and normalization on both build and device. Precompute
   sense vectors in the build pipeline for the portable model; avoid a large
   first-launch synchronous job. Any Apple-native indexing must be generated
   with the matching revision or built asynchronously and cached locally.
   Do not promise exact model size, speed or ranking before measuring.
4. Hybrid ranking: exact headword matches retain priority for direct lookup;
   combine lexical/semantic rank for phrases, group by entry ID and retain
   the best matching sense. Apply explicit user filters after retrieval;
   frequency may be a tie-breaker, not a proxy for meaning. Cap results,
   cancel stale requests, perform work away from the UI thread. Relevance
   scores are not probabilities. Avoid fabricated confidence percentages.
5. Category search uses the same engine, with curated category descriptions
   and aliases as searchable metadata. Save arbitrary queries locally
   with user-editable labels. No cloud requests, required LLM or paid API.
   If semantic assets are unavailable, label lexical-only mode accurately.

## Reuse and evaluation

OneLook/Datamuse's means-like search is a useful behavioral reference,
not a required service: https://www.datamuse.com/api/
Apple sentence similarity: https://developer.apple.com/documentation/naturallanguage/finding-similarities-between-pieces-of-text
Candidate portable model: https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2
Reuse supported libraries, not a cloned reverse-dictionary product.
Verify model/data licenses and keep notices before bundling.

Before enabling semantic search by default, assemble a fixed evaluation set
with direct words, category aliases, paraphrases, figurative/emotional
queries, ambiguous senses, negation and absent concepts. Record acceptable
matches in the top 5/10, compare lexical vs hybrid retrieval, inspect false
positives, measure cold/warm latency, memory and artifact size on device.
Test empty/error states, query cancellation, offline mode, VoiceOver,
Dynamic Type, swipe/list parity and saved query persistence. Ensure browsing
does not mutate FSRS state or widget schedules. Do not package an IPA just
for a design change.

## Implementation order

A. Explore shell, general category index, exact word search and saved custom
   query state.
B. Unified sense index, category metadata, lexical phrase search and tests.
C. Semantic retrieval benchmark and hybrid ranking; list/swipe result views.
D. Integrate the crimson editorial visual pass and native Liquid Glass.
E. Preflight compilation and simulator/device validation before release.

No runtime code or feature verification is implied by this specification.


## Revision 2: vocabulary growth and the library metaphor

The owner clarified that expanding vocabulary is the primary objective, not merely
finding a familiar synonym. Explore defaults to a discovery-oriented ranking:
first establish semantic relevance at the individual sense level, then elevate
unfamiliar, uncommon and obscure words that actually fit. Preserve exact-word
lookup as a distinct intent. Offer a continuous Uniqueness slider with a balanced default, as specified in revision 3 below; it replaces the earlier three-mode selector. Never sacrifice semantic accuracy to
rarity. Do not treat low corpus frequency as proof of difficulty or unfamiliarity;
use observed frequency, register labels and explicit known-word feedback
separately. Unknown frequency is not proof of rarity. Avoid known words in
discovery where enough relevant alternatives exist, but preserve direct lookup.
Label archaic, obsolete, dialectal, technical and borrowed terms accurately.
Show useful distinctions and source-backed meanings; do not invent words.
If the relevant rare-word pool is exhausted, say so instead of padding results.

The current candidate pipeline filters out Zipf values below 2 and forms
outside lowercase ASCII, so it cannot satisfy the obscure vocabulary requirement
by itself. Evaluate a separate rare-word source and import path, including
Wiktionary/Kaikki and appropriate historical lexical sources, with license,
sense and usage-label validation. Do not discard infrequent words solely for
lack of wordfreq coverage. Keep automated discovery approval separate from
searchable dictionary entries. Evaluate rare relevant results and novelty
alongside precision on the reverse-dictionary benchmark, including cases with
no valid rare match. No invented corpus sizes or quality guarantees.

Explore's category presentation will use a book/library metaphor inspired by
the owner's previously shared record-app reel. The original reel's book
interaction has not been recovered; exact motion and layout remain pending
reference inspection. Provisional direction: typographic book covers or spines,
quiet crimson/white/ink materials, open-to-reading transition, accessible list
alternative, and locally saved reading position. Built-in categories and
custom saved semantic queries can be volumes; custom titles and covers are
proposed, not approved details. Keep fast search available without opening a
book. Page turn is optional and must respect Reduce Motion; no simulated glass
on paper. The library is a visual layer over the same search and category engine,
not a separate database. These additions are design requirements, not shipped
features.


## Revision 3: continuous uniqueness preference

Use one accessible Uniqueness slider from Everyday through Balanced to Obscure
instead of the three-mode ranking selector. Proposed default: 60/100, favoring
vocabulary growth while preserving a mix of practical and less familiar words.
The numeric scale is a preference, not a measured rarity score. Do not equate
rarity, difficulty, usefulness, or personal familiarity.

Apply the preference to Discover, category volumes, and phrase-to-word Explore
results. Exact and prefix word lookup must not be distorted by it. Store a global
default locally, with optional per-search/volume override; never change the
user's learning difficulty automatically. Widgets and notifications can inherit
the global preference once a validated broader discovery pool is available.
Keep semantic relevance as a hard prerequisite in Explore: retrieve relevant
senses first, then diversify and rerank eligible words. Favor a mix of frequency
bands and unfamiliar words rather than sorting exclusively by rarity. At high
settings, make genuinely obscure but relevant senses more prominent without
inventing matches or padding sparse results. Unknown frequency stays unknown;
usage labels and personal known-word history remain separate signals. Explicit
known-word feedback can downrank familiar items without hiding direct lookup.

Provisional balanced mix for a sufficiently large eligible pool: roughly 30%
everyday/practical, 50% uncommon, 20% rare. These are soft sampling targets,
not fixed percentages or measured results; redistribute when a band lacks
relevant entries. Tune against a fixed relevance and novelty evaluation set.
Include tests for all slider endpoints, monotonic aggregate rarity preference,
exact lookup invariance, sparse result pools, persistence and accessible labels.
Use a native slider with crimson tint and qualitative endpoint labels; allow
reset to default. This is a design decision, not implemented runtime behavior.


## Revision 4: initial Explore implementation

The supplied Book Flip reel has now been reviewed. The target interaction is
a spine-to-cover transition with surrounding books moving aside. Reading
pages are a lexūne extension, not an observed part of the reel. The initial
SwiftUI shelf is a tap-selectable animated width change with a slight 3D spine
angle, not yet the fully interactive spine rotation or physical page curl.

Explore now replaces the visible Lexicon tab while preserving its internal
tab identifier and dictionary detail. Eleven built-in volumes, searchable
titles/subtitles/keywords, locally saved custom queries, explicit word/meaning
search modes, and list or horizontally paged reading results are implemented
in source. A global Explore preference defaults to 60; results can override
it for their current session. Exact/prefix search bypasses this preference.

The meaning preview uses whole-token overlap on real English definitions
and headwords across both SQLite pools, selects a single matched sense per
entry, and applies a bounded frequency and familiarity bias. It is explicitly
labeled lexical, not semantic. Frequency data currently covers the staged
candidates; seed entries with unknown frequency remain neutral. No guaranteed
frequency mixture, true obscure-word expansion, embedding model, persistent
per-book override/reading position, Discover/widget/notification integration,
or full Liquid Glass treatment is implemented in this batch. Custom volume
titles currently equal their saved query.

Added ranking, volume-validation and bundled-database regression tests.
Standalone ranking assertions were checked using the same logic on Linux;
Xcode, SwiftUI rendering, full XCTest suite, live latency and physical-device
behavior remain unverified. No IPA build was triggered.


## Revision 5: rare selection and native material prototype

Added opt-in measured rare frequency tiers (Zipf [1,1.5) and [1.5,2)),
enabled in CI at 1,500 per tier, and source-aware seed frequency annotation.
Unmeasured forms remain excluded from this frequency selection path; separate
rare source ingestion remains outstanding. A MiniLM full-corpus benchmark
is available for development evaluation, not integrated into runtime search.
The uniqueness slider still reranks lexical results, and no actual
distribution target or global widget preference is enforced yet.

The shelf now separates front cover and spine faces, rotates each with
perspective, and animates the layout width. This is a visual prototype,
not a physical book simulation or a page curl. The system tab bar is
allowed to render natively on iOS 26, and availability-aware native glass
button styles are used for initial Explore and Discover actions. Older iOS
and reduced transparency use ordinary controls. Xcode 26 selection and
production font fetching are added to CI. Full crimson styling, the complete
Book Flip interaction, semantic model evaluation, and iOS validation remain
outstanding. No IPA or preflight run has been initiated in this batch.


## Revision 6: verified native baseline (2026-12-09)

GitHub Actions preflight #1 succeeded for source commit
`9441186f6cdcc82059bf0e8e4dca6dc3516678e6`:
https://github.com/xaniess/lexune/actions/runs/48258595299

- Linux: 13 Python tests passed; the full dictionary build reproduced 16,615
  English headwords, including 15,000 candidate entries with 40,050 candidate
  senses and zero skipped imports. 1,532 seed entries have measured frequency;
  83 remain unknown. The curated discovery pool is unchanged.
- macOS: Xcode 26.3, font fetch, App Group check/project generation,
  simulator build-for-testing, and 213 Swift unit tests passed (zero failures).
  Confirmed tests include neutral browsing, Explore ranking, volume validation,
  bundled dictionary lookup and notification planning.
- This verifies compilation and the exercised unit behavior, not native visual
  fidelity, live notification delivery, widget signing/refresh, or IPA packaging.
  The benchmark harness helpers passed but the actual MiniLM experiment did not
  run. Semantic retrieval, full crimson styling, physical Book Flip refinement,
  expanded discovery eligibility and global uniqueness remain open.

Use this source revision as the green comparison baseline for the next
implementation batch. Prioritize a coherent white/crimson visual pass and
simulator visual inspection; keep the existing test gate before packaging.


## Revision 7: pull-out bookshelf motion

Explore retains lexūne's existing typographic paper covers, colored cloth
spines, category titles, and the native reading pager. Inspired by the
pull-out/rotate interaction at https://beui.dev/components/motion/bookshelf,
the SwiftUI shelf now uses its own two-face book geometry and one shared
perspective camera. Each volume moves slightly forward and upward before
turning around its connected spine/cover edge. Neighbor slots follow the
actual projected footprint at every intermediate animation frame. Paper and
cloth have subtle deterministic grain and lighting, and the selected volume
casts a slightly deeper shadow.

The first tap previews a spine; tapping its exposed cover opens the existing
reader. The explicit Open volume button and All volumes list remain available.
Horizontal drags interpolate adjacent volumes; selection emits native haptic
feedback. Reduce Motion switches to static spine and cover poses without
the pull or animation. The shelf renders nearby volumes only, including
personal volumes, while preserving its selection and standard navigation.

This change is presentation-only and does not modify search or ranking.
The projection uses two rigid connected faces, not a full 3D mesh or
physical page curl. The unit suite exercises the hinge, projection bounds,
pull sequence, layout and motion preferences; the simulator smoke test
exercises taps, swipes, reader navigation, and takes collapsed/selected shelf
screenshots. Visual inspection and device testing remain necessary.

Preflight 50525389256 compiled the app and passed all 226 Swift unit tests,
including the projection geometry. The simulator verified first selection,
cover-to-reader navigation, and selection preservation on return. It then
stalled on the tap to select the preceding book. The follow-up keeps stable
rectangular HStack buttons with decorative projections outside hit testing,
isolates selection animation to the shelf, and caches surface grain paths.
The reverse-selection and swipe checks remain required in the simulator test.

Preflight 50963207951 passed the 226 unit tests, the cover-to-reader
round trip, and reverse tap selection. It then failed the horizontal swipe
assertion. The next revision replaces the iOS 18+ simultaneous SwiftUI drag
with a native directional pan attached to the stationary shelf viewport.
The recognizer rejects vertical/diagonal gestures before claiming a touch,
gives a competing scroll pan priority after rejection, and applies the same
selection threshold and animated geometry on horizontal swipes. iOS 17
retains the SwiftUI fallback using stable global coordinates. The new
preflight exercises both swipe directions and vertical scrolling initiated
on the book cover. Native recognition and iOS 17 fallback remain unverified
until the respective simulator/device tests run.
