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

The database is a development artifact, not yet bundled or read by SwiftUI.
The original JSON corpus remains the runtime source until a tested migration
exists. Existing saved words and FSRS state must continue resolving to the same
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
