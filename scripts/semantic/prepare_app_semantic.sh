#!/usr/bin/env bash
# Optional private development assets. The input database MUST be the same
# generated snapshot bundled by prepare_app_dictionary.sh. No asset publishing.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
test -s build/lexicon.sqlite
test -s WordOfTheDay/LexiconResources/lexicon.sqlite
cmp build/lexicon.sqlite WordOfTheDay/LexiconResources/lexicon.sqlite
if [[ -e WordOfTheDay/SemanticResources ]]; then
  echo "SemanticResources already exists; move the old generated folder before regenerating."
  exit 1
fi
python3 -m venv .coreml-venv
PY=.coreml-venv/bin/python
"$PY" -m pip install torch==2.7.0 coremltools==8.3.0 transformers==4.48.2 sentence-transformers==5.1.2 'numpy<2'
mkdir -p build
OUT=$(mktemp -d build/semantic-app.XXXXXX)
export HF_HUB_DISABLE_TELEMETRY=1 HF_HUB_DISABLE_XET=1 TOKENIZERS_PARALLELISM=false
"$PY" scripts/semantic/export_coreml.py --output "$OUT" --precision float16 --finite-attention-mask
"$PY" scripts/semantic/build_native_index.py --database build/lexicon.sqlite --output "$OUT"
swiftc -O WordOfTheDay/Features/Explore/Semantic/*.swift \
  WordOfTheDay/Features/Explore/ExploreRanking.swift \
  WordOfTheDay/Features/Lexicon/LexiconDatabase.swift \
  scripts/semantic/probe_native_retrieval.swift -o "$OUT/retrieval-probe"
"$OUT/retrieval-probe" --self-test
"$OUT/retrieval-probe" "$OUT" build/lexicon.sqlite build/semantic-app-metrics.json
# Only copy these five runtime resources. Private evaluation fixtures and
# generated reference embeddings never enter the app bundle.
DEST=WordOfTheDay/SemanticResources
mkdir "$DEST"
cp -R "$OUT/MiniLM.mlpackage" "$DEST/"
for item in vocabulary.json index.json vectors.int8 scales.f32; do
  cp "$OUT/$item" "$DEST/"
done
printf '%s\n' "MiniLM revision 1110a243fdf4706b3f48f1d95db1a4f5529b4d41" \
  "Upstream model: https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2" \
  "Private development experiment; review complete model and dictionary notices before distribution." > "$DEST/SEMANTIC-NOTICE.txt"
