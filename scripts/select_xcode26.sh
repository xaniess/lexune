#!/usr/bin/env bash
set -euo pipefail
# Prefer the newest stable installed Xcode 26 (no beta paths).
XCODE=$(python3 - <<'PY'
import glob, re
from pathlib import Path
choices = []
for p in glob.glob('/Applications/Xcode_26*.app'):
    m = re.fullmatch(r'Xcode_(26(?:\.\d+){0,2})\.app', Path(p).name)
    if m:
        choices.append((tuple(map(int, m.group(1).split('.'))), p))
if not choices:
    raise SystemExit("No stable Xcode 26 installation found")
print(max(choices)[1])
PY
)
sudo xcode-select -s "$XCODE/Contents/Developer"
xcodebuild -version
xcodebuild -showsdks
sdk=$(xcrun --sdk iphoneos --show-sdk-version)
[[ "${sdk%%.*}" -ge 26 ]] || { echo "iOS 26 SDK required"; exit 1; }
