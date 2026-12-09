#!/usr/bin/env bash
# Rebuild the pinned dictionary outside the source tree, then bundle one copy
# in the app (not in the widget). Run before XcodeGen.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
python3 -m venv .venv
PY=.venv/bin/python
"$PY" -m pip install -r scripts/lexicon/requirements-wordnet.txt -r scripts/lexicon/requirements-frequency.txt
"$PY" -m unittest discover -s scripts/lexicon
"$PY" scripts/lexicon/build_lexicon.py --output build/lexicon.sqlite
"$PY" scripts/lexicon/import_wordnet.py --database build/lexicon.sqlite --download
"$PY" scripts/lexicon/select_candidates.py --database build/lexicon.sqlite --output build/english-candidates.csv --rare-per-tier 1500
"$PY" scripts/lexicon/import_candidates.py --database build/lexicon.sqlite --candidates build/english-candidates.csv
"$PY" scripts/lexicon/annotate_seed_frequencies.py --database build/lexicon.sqlite
mkdir -p WordOfTheDay/LexiconResources
cp build/lexicon.sqlite WordOfTheDay/LexiconResources/lexicon.sqlite
