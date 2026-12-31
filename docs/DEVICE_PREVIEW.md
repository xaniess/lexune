# Device preview (0.0.8 development build)

The integration branch combines the validated native bookshelf motion
(commit 5a4f30b, iOS preflight 51259623606) with the semantic retrieval
experiment (commit 70b0468, benchmark 50963926255). This is not an App Store
release or Apple-signed IPA.

## Validation gates

- Dictionary generation, coverage and deterministic corpus check.
- Native benchmark: exact lexical rank/sense parity on all 34 cases and
  unchanged hybrid numerical gates. Experiment 008 measured 52.47 ms
  median warm query on macOS CPU, versus 617.83 ms in experiment 007;
  this is not a phone latency measurement.
- Complete native unit suite; real left/right swipes, vertical scroll,
  tap/reader/back navigation, collections and lexical fallback UI.
- Asset-enabled UI: swipe to a book, open it and verify hybrid retrieval;
  search for a phrase and change uniqueness without falling back silently.
- Release device compilation, asset presence and byte parity checks,
  widget exclusion, ad-hoc packaging and IPA archive integrity.
  Package verification also requires the exact reviewed license bundle, font
  digests, model revision and dictionary/index notice. Passing combined
  preflight may publish the extractable preview IPA for seven days in public
  CI. No private repository is required. The packaging-only manual workflow
  remains private-artifact-only.

## Build a personal test IPA locally (macOS)

Use a clean checkout of this branch with Xcode 26, XcodeGen, and Python 3.11
and 3.12 installed. From the repository root:

```bash
# Use Python 3.12 for dictionary generation.
python3 --version
bash scripts/lexicon/prepare_app_dictionary.sh
.venv/bin/python scripts/lexicon/check_vocabulary_coverage.py --database build/lexicon.sqlite
bash scripts/fetch_fonts.sh
bash scripts/check_appgroup_sync.sh
python3 scripts/generate_app_icon.py

# Use Python 3.11 for Core ML conversion (make python3 resolve to 3.11).
python3 --version
bash scripts/semantic/prepare_app_semantic.sh
xcodegen generate
bash scripts/package_device_preview.sh "$PWD/build/device-preview"
```

The IPA is a locally packaged **ad-hoc signed** archive, not an installable
Apple-signed application. Sign using your own authorized development or
sideload provisioning, preserving compatible bundle and App Group
identifiers for the app and its widget. Alternatively open the generated
Xcode project, configure personal device signing (see project.local.yml.example),
then select the physical iPhone and run. Never commit signing credentials.

The completed source-license review is documented in PUBLICATION.md; the
preview package still needs to pass the combined native gate before upload.
App Store terms/DRM and signing require separate review. Physical-device
performance, widget refresh and entitlements are not verified by compilation
alone.

## Device widget checks (0.0.6)

The widget builds a batch of future entries from its own bundled corpus; it can
render without the app running. Signed app and widget must both have a valid
`group.studio.lutera.lexune` App Group for the rotation setting, theme and
bookmarks to sync. Settings → Widget rotation now warns if the app cannot open
the group, and Refresh widgets requests a fresh timeline. iOS controls when
entries are rendered. With inaccessible shared storage the widget still
selects words from its own corpus using local defaults; bookmarking is disabled
rather than claiming to save into the app.

For sideloading, install the complete IPA, including
`PlugIns/WordWidgetExtension.appex`, sign both targets with the same authorized
team and compatible profiles, launch Lexūne once, then remove and re-add a
stuck Home or Lock Screen widget. If the group warning persists, inspect the
signing tool's extension and App Group options. Passing the source/package
checks does not prove a re-signed extension can launch on a physical phone.

## Personal re-signing with an authorized App Group

The public preview uses the default group in both Info.plists. If a personal
provisioning profile lists different groups, reserve one for Lexūne and run the
local personalizer on the fully validated preview IPA:

```bash
python3 scripts/configure_sideload_group.py lexune-0.0.8-device-preview.ipa \
  lexune-0.0.8-personal.ipa --group 'group.YOUR_AUTHORIZED_GROUP'
```

The output is **not signed**; its placeholder signatures must be replaced by
the signing tool for both app and widget, using a profile that authorizes the
chosen group. In Feather, keep the widget extension and provisioning profile,
use the profile's entitlements (do not merge the old placeholder App Group),
and keep the same installed app bundle identifier to update in place. Launch
the app first, then remove and re-add widgets. No certificate or personal
identifier is needed by public CI. The script changes only the two Info.plists
and verifies that all other archive entries are preserved exactly. The app
namespaces its personal-group storage and copies known old settings once when
available. A shared entitlement is not a privacy boundary against other apps
with access to that group.

## Temporary widget diagnostics (0.0.8)

Add the three diagnostic widgets from the Home Screen gallery after signing
and launching the app. Add them to the Home Screen, not just the gallery:

- **1. WidgetKit check**: a live timeline with no app group, corpus, AppIntents,
  or custom rendering. A placeholder here points to extension execution or
  signing/WidgetKit registration, rather than the Lexune word provider.
- **2. App Group check**: verifies the extension can open its configured group
  and reports whether it uses the default or personal configuration (no ID).
- **3. Word pipeline check**: runs the normal timeline plan but displays only
  system text. If this succeeds while the regular widget stays blank, focus on
  AppIntent configuration, configuration overrides, or the custom widget view.

These are temporary device-only troubleshooting aids. They do not transmit
anything, and the regular word widget remains available unchanged. A successful
simulator/packaging build is not a substitute for a physical signed device test.
