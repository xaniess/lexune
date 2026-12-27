#!/usr/bin/env bash
# Download the exact OFL font masters and check their reviewed Git blob hashes.
set -euo pipefail
cd "$(dirname "$0")/.."
DEST=WordOfTheDay/Resources/Fonts
mkdir -p "$DEST"
FONT_ROWS=$(python3 - <<'PY'
import json
from pathlib import Path
manifest = json.loads(Path("WordOfTheDay/LegalResources/manifest.json").read_text())
for font in manifest["fonts"]:
    print("|".join((font["name"], font["url"], font["git_blob_sha"])))
PY
)
while IFS='|' read -r name url expected; do
  echo "Fetching $name (pinned)"
  tmp=$(mktemp "$DEST/.font.XXXXXX")
  if ! curl -fsSL --retry 5 --retry-delay 2 --retry-all-errors "$url" -o "$tmp"; then
    rm -f "$tmp"
    exit 1
  fi
  if [[ "$(git hash-object "$tmp")" != "$expected" ]]; then
    rm -f "$tmp"
    echo "Unexpected font bytes: $name" >&2
    exit 1
  fi
  mv "$tmp" "$DEST/$name"
done <<< "$FONT_ROWS"
