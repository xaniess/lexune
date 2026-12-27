#!/usr/bin/env bash
# Build a local device IPA containing the already-generated semantic preview.
# The ad-hoc signature is a packaging placeholder, NOT installable on its own.
# No credentials, uploads, or distribution are performed by this script.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
[[ "$(uname -s)" == Darwin ]] || { echo "This step requires macOS and Xcode."; exit 1; }
[[ $# -eq 1 ]] || { echo "Usage: $0 /absolute/path/to/new-output-directory"; exit 2; }
OUT="$1"
[[ "$OUT" == /* ]] || { echo "Output directory must be absolute."; exit 2; }
[[ ! -e "$OUT" ]] || { echo "Output path already exists; choose a new directory."; exit 2; }
test -d WordOfTheDay.xcodeproj
test -s WordOfTheDay/LexiconResources/lexicon.sqlite
RES=WordOfTheDay/SemanticResources
test -d "$RES/MiniLM.mlpackage"
for f in vocabulary.json index.json vectors.int8 scales.f32 SEMANTIC-NOTICE.txt; do test -s "$RES/$f"; done
mkdir -p "$OUT/Payload"
xcodebuild -project WordOfTheDay.xcodeproj -scheme WordOfTheDay \
  -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' \
  -derivedDataPath "$OUT/DerivedData" CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO COMPILER_INDEX_STORE_ENABLE=NO build

ditto "$OUT/DerivedData/Build/Products/Release-iphoneos/WordOfTheDay.app" "$OUT/Payload/WordOfTheDay.app"
APP="$OUT/Payload/WordOfTheDay.app"
WIDGET="$APP/PlugIns/WordWidgetExtension.appex"
test -d "$WIDGET"
test -s "$APP/lexicon.sqlite"
cmp WordOfTheDay/LexiconResources/lexicon.sqlite "$APP/lexicon.sqlite"
test -d "$APP/SemanticResources/MiniLM.mlpackage"
for f in vocabulary.json index.json vectors.int8 scales.f32 SEMANTIC-NOTICE.txt; do
  test -s "$APP/SemanticResources/$f"
  cmp "$RES/$f" "$APP/SemanticResources/$f"
done
diff -qr "$RES/MiniLM.mlpackage" "$APP/SemanticResources/MiniLM.mlpackage"
test ! -e "$WIDGET/lexicon.sqlite"
test ! -e "$WIDGET/SemanticResources"
python3 scripts/verify_release_assets.py --app "$APP"
# The signing tool must re-sign both app and widget with a matching App Group.
codesign --force --sign - --entitlements WordWidget/WordWidget.entitlements "$WIDGET"
codesign --force --sign - --entitlements WordOfTheDay/App/WordOfTheDay.entitlements "$APP"
codesign --verify --deep --strict "$APP"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Info.plist")"
BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Info.plist")"
(
  cd "$OUT"
  zip -qry "lexune-$VERSION-device-preview.ipa" Payload
  unzip -tq "lexune-$VERSION-device-preview.ipa"
  echo "Device preview package validated: $VERSION ($BUILD)"
  shasum -a 256 "lexune-$VERSION-device-preview.ipa"
)
