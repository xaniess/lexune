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
