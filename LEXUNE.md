# lexūne — product and engineering specification

## Intent

A private, offline-first iPhone vocabulary companion by lūtera. No subscriptions, ads, mandatory accounts or required backend. Prioritize the owner's daily use over public distribution.

## Development principles

Research before implementation. Identify reusable components, verify their licensing and limitations, and combine the best ones with original functionality. An upstream clone is a temporary technical baseline, never the finished product. Preserve credit and avoid replacing working infrastructure just for naming symmetry. Apply this approach to future lūtera projects as well.

Treat a compile, device installation and feature verification as separate milestones. Do not describe planned features as shipped. Keep stable word IDs and preserve personal learning data across corpus updates.

## Baseline

Upstream: https://github.com/lukefwalton/a-new-word-every-day
Revision: e1788220ab6584047b06e816ad6e25076e095305

Native SwiftUI, XcodeGen, WidgetKit, shared App Group, local seed corpus, difficulty calibration, exploration, saved words, pronunciation and FSRS review. English is the personal-use priority; retain existing Japanese support until there is a reason to remove it. Existing LFW design system remains temporary.

The v0.0.1 GitHub Actions build succeeded. Physical installation and App Group behavior remain unverified. Upstream docs in docs/ and archived workflows describe the donor, not the lexūne product.

## Architecture direction

- Lexicon: source-aware, versioned word/sense data, with stable IDs; separate searchable dictionary from curated discovery.
- Explore: replace the Lexicon tab with general categories, searchable custom topics, exact word lookup and offline phrase-to-word retrieval. A saved custom category is a local saved query. See [Explore specification](docs/EXPLORE.md).
- Data pipeline: evaluate Open English WordNet, Wiktionary/Kaikki, wordfreq and CMUdict. Preserve separate license and attribution metadata. Do not merge raw datasets until compatibility and schema are reviewed. Geofront may enrich examples and tags offline; validate against lexical sources.
- Discovery: deterministic scheduling, difficulty, intent/category, history and known-word feedback. Share selection policies across app, widgets and notifications without requiring identical presentation.
- Learning: retain the existing FSRS implementation and saved-word state; add semantic comparisons and context over time.
- Notifications: opt-in native local scheduling; configurable frequency and quiet hours, bounded pending queue, exact-word navigation, replenishment when opened. No guarantee of indefinite offline delivery without opening the app.
- Widgets: configurable best-effort rotation; exact-word navigation even when the timeline is stale. iOS controls actual delivery and refresh budgets.
- UI: editorial, typography-first lūtera identity. Replace inherited visuals deliberately, not just rename the donor. Accessibility and legibility on compact widgets are essential.

## Milestones

- 0.0.1: compilation and packaging baseline (passed); installation and device checks still open.
- 0.0.2: own documentation, remove inherited support links, configurable rotating widget selection and exact-word links; source committed, build and device verification pending. Retain proven project structure.
- 0.0.3: local notification source and a versioned SQLite seed-corpus builder with provenance and ID validation; see scripts/lexicon/README.md. No external dataset import or runtime SQLite migration yet. No bulk import until licenses are checked. Notification scheduler is opt-in, primary-language only, uses a maximum of 56 pending word alerts and refills on launch/foreground or preference changes. Build and device testing pending.
- 0.0.4: WordNet and wordfreq live import verified on Windows; 12,000 candidate headwords and 36,169 candidate senses. Offline SQLite lookup and English Lexicon tab are committed; compilation/device tests pending. Dictionary-only candidates are deliberately excluded from practice and discovery. Related words currently resolve within curated or candidate groups, not across both. Richer discovery and learning history remain next milestones.
- 0.0.5 target: crimson editorial UI and native Liquid Glass; Explore category index and reverse-dictionary retrieval, implemented and evaluated incrementally. See DESIGN.md and docs/EXPLORE.md. Semantic retrieval is planned, not verified.
- 0.1.0: coherent lūtera UI, integrated personal-use replacement for Monkey Taps.

Versions are targets, not release promises.

## Build and install

Run the manual workflow on GitHub Actions (macOS runner; private-repository minutes are limited). Download and extract the IPA artifact. Use Feather with the existing UDIDRegistrations certificate and provisioning profile. Keep extensions; check whether the actual signed app and widget share the required App Group. Do not commit signing credentials or provisioning profiles.

Before another IPA build, review pending changes, run available static/unit checks and agree on the batch. Verify on iPhone: onboarding, persistence, discovery, saved words, pronunciation, home/lock widgets, widget navigation, interactive save, and widget refresh. If signing rewrites entitlements, investigate before assuming shared state works.

## Attribution

Retain upstream MIT LICENSE, NOTICE, font and corpus attribution, and history. New data sources and original additions must be documented separately. Upstream project names in internal targets and archived documents are intentionally retained until refactoring can be verified.
