# lexūne lexical pipeline

This is an independent, standard-library Python foundation for a source-aware
dictionary. It imports the existing English and Japanese seed corpora, preserves
their exact word IDs, and builds a versioned SQLite database. It has separate
tables for word senses, provenance, usage examples, tags and semantic links.
The latter three are empty until curated data is imported.

From the repository root:

```powershell
python -m unittest discover -s scripts/lexicon
python scripts/lexicon/build_lexicon.py --output build/lexicon.sqlite
```

The database is generated and bundled for the v0.0.4 SwiftUI Lexicon tab by the build workflow; iOS validation is pending.
The original JSON corpus remains the source for discovery and learning. Existing saved words and FSRS state must continue resolving to the same
IDs after migration.

Next source adapters: Open English WordNet (senses and relations), Wiktionary
(pronunciation and etymology), wordfreq (frequency, not definitions), CMUdict
(pronunciation). Pin source versions and verify each data license before
importing. Never claim a source is integrated merely because it was researched.
Keep attribution at source and field level where mixed licensing requires it.

## First external adapter: Open English WordNet 2025

Uses Wn 1.1.1 instead of a custom parser. Install the pinned dependency in a
local virtual environment, then explicitly download the 2025 edition:

```powershell
python -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r scripts/lexicon/requirements-wordnet.txt
.\.venv\Scripts\python.exe scripts/lexicon/import_wordnet.py --database build/lexicon.sqlite --download
```

Subsequent runs omit --download. The Wn cache is stored next to the generated
database. The import is transactional and idempotent for the pinned source.
It adds WordNet definitions and sense-specific synonym links for exact matches
in the English seed corpus, leaving original word IDs, difficulty bands,
Japanese entries and seed definitions untouched. It does not yet add new
headwords to discovery. The full WordNet dictionary is cached locally for
future candidate selection. Rebuilding the seed database replaces its contents,
so run the enrichment adapter again after rebuilding.

Source: Open English WordNet contributors, 2025 edition, CC BY 4.0, derived from
Princeton WordNet. Preserve source attribution and applicable WordNet notices
before distribution; see https://github.com/globalwordnet/english-wordnet
and https://en-word.net/downloads.

The fixture test does not need Wn or network access. Real-source validation and
runtime SQLite integration remain outstanding.

## Frequency-ranked expansion candidates

After the WordNet download and seed import, run:

```powershell
.\.venv\Scripts\python.exe -m pip install -r scripts/lexicon/requirements-frequency.txt
.\.venv\Scripts\python.exe scripts/lexicon/select_candidates.py --database build/lexicon.sqlite --output build/english-candidates.csv
```

This uses Wn and wordfreq 3.1.1 to shortlist up to 4,000 new headwords in each
of three Zipf frequency ranges: [2,3), [3,4), and [4,5). The actual count
depends on the source. It excludes existing seed entries, uppercase forms,
multiword terms and non-ASCII forms in this first pass. These are frequency
tiers, not difficulty ratings or quality guarantees. The CSV is a staging
artifact; the runtime corpus and lexicon database are unchanged. Later passes
must validate senses, register, suitability, examples and discovery difficulty.

Frequency source: Robyn Speer, wordfreq 3.1.1, Apache-2.0 code and separately
licensed data (including CC BY-SA 4.0). Preserve the upstream NOTICE and
applicable attribution/share-alike requirements for redistributed derived data:
https://github.com/rspeer/wordfreq/blob/master/NOTICE.md .
The candidate file remains local under build/. No public redistribution is
planned. Fixture tests need neither external package nor internet.

## Import expansion candidates into the development dictionary

After generating the candidate CSV, run:

```powershell
.\.venv\Scripts\python.exe scripts/lexicon/import_candidates.py --database build/lexicon.sqlite --candidates build/english-candidates.csv
```

The importer reads exact OEWN lemmas, stores their definitions, parts of speech
and synset identifiers, and records the frequency data source. Unreviewed
entries and senses live in separate candidate tables, with no difficulty
assignment. The curated entries and senses are unchanged. Re-importing replaces
only the candidate snapshot in a transaction, and errors roll it back.
Candidate IDs use the same stable hashing rule as the seed corpus, with collision
checks. Windows live import verified: 12,000 candidates, zero skipped, 36,169 candidate senses. The offline lookup layer is now implemented in SwiftUI; iOS validation and discovery approval remain outstanding.

## Bundle the offline dictionary

Both manual GitHub workflows regenerate the database on Linux using the pinned
dependencies in prepare_app_dictionary.sh, then transfer just the SQLite file
to the macOS runner. The widget continues using the smaller JSON seed corpus.
The device build checks that the database exists in the app and not the widget.

For a local Windows development copy (after the previous import succeeded):

```powershell
Copy-Item build/lexicon.sqlite WordOfTheDay/LexiconResources/lexicon.sqlite
```

Generated databases are ignored by Git. The new Lexicon tab reads the bundle
in read-only mode and searches English entries and candidates by prefix, displays
definitions with source labels, and links same-sense synonyms inside each pool.
Candidate entries are not yet eligible for saving or spaced repetition.
The original JSON learning corpus and user-state IDs are untouched.


## Measured rare vocabulary and semantic evaluation

The existing 12,000-candidate shortlist can be expanded by passing
`--rare-per-tier 1500` to select_candidates.py. This adds up to 1,500
headwords in each of [1,1.5) and [1.5,2), without replacing the existing
three selection tiers. wordfreq's large list has a minimum observed Zipf
score of 1; zero indicates missing data, not a proven rare word. The new
tiers are selection labels, not guarantees about individual usage.

After pulling, run these commands from the root using the existing cache:

```powershell
python -m unittest discover -s scripts/lexicon
.\.venv\Scripts\python.exe scripts/lexicon/select_candidates.py --database build/lexicon.sqlite --output build/english-candidates.csv --rare-per-tier 1500
.\.venv\Scripts\python.exe scripts/lexicon/import_candidates.py --database build/lexicon.sqlite --candidates build/english-candidates.csv
.\.venv\Scripts\python.exe scripts/lexicon/annotate_seed_frequencies.py --database build/lexicon.sqlite
```

The last step records measured English seed frequencies and their provenance;
missing frequencies remain NULL. No difficulty, saved-word or discovery
membership changes. The CI dictionary builder runs all these steps.
The maximum English target is 16,615, but the actual number depends on the
available WordNet entries and frequency coverage. The previous 12,000
candidate import was verified; this expanded import has not been run yet.

For deeper rarity, evaluate a separate Wiktionary/Kaikki adapter with a
pinned snapshot, source/usage labels and independent missing-frequency
handling. No Wiktionary data has been added by this change.

### Optional MiniLM experiment

The benchmark_semantics.py script compares a neutral lexical baseline with
full-corpus sentence-vector retrieval using all-MiniLM-L6-v2. It requires
a separate development environment with sentence-transformers installed;
do not add its dependencies to the app or dictionary build. Provide a full
model revision SHA, and optionally --local-only after caching model files.
Example pinned model revision:

https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2/tree/119db08db89d1ebea18d6ca349f22ef21052e0d5

```powershell
python scripts/lexicon/benchmark_semantics.py --database build/lexicon.sqlite --output build/semantic-report.json --revision 119db08db89d1ebea18d6ca349f22ef21052e0d5
```

The benchmark produces real definitions, top-ten results, example-hit
counts for ten queries, vector storage and timing. Expected words are
illustrative and incomplete, so human sense-level review is required.
The model and benchmark have not been executed. Apple NaturalLanguage is
still a candidate for a separate device benchmark; no semantic model has
been chosen for the runtime.
