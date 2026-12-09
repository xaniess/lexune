# lexūne

*Find the words you never knew you needed.*

A personal vocabulary companion by lūtera. Discover expressive, useful language throughout the day, without a subscription, account or cloud service.

**Personal-use development • iOS 17+ • Offline-first**

## Direction

lexūne is being built around a personal lexicon, not just a word of the day. The goal is to connect active browsing, home and lock screen widgets, and configurable word notifications to a single learning experience. Explore replaces the Lexicon tab in development source: category volumes, direct word lookup and a lexical phrase-search preview. Full semantic retrieval and native Liquid Glass remain planned. See [Explore](docs/EXPLORE.md) and [visual specification](DESIGN.md).

## What's here today

- Native SwiftUI app with an offline seed corpus, difficulty calibration and continued word exploration.
- Home and lock screen widgets, saved words, on-device pronunciation, and FSRS review.
- An automated macOS build workflow producing an IPA for personal signing.
- v0.0.3 development source: configurable widget rotation, exact-word links, and opt-in local notifications (1–8 per day, configurable waking hours). iOS build and device verification pending.
- A [lexical pipeline](scripts/lexicon/README.md) that combines seed corpora, Open English WordNet and wordfreq. Windows live import verified: 13,615 English entries, including 12,000 dictionary-only candidates.
- v0.0.4 development source: an offline English Lexicon tab with prefix search, definitions, source labels and sense-specific related words. The database is generated in CI and bundled in the app only. iOS testing is pending.
- Neutral discovery browsing: swipe vertically or use Previous / Next without changing difficulty or saved words; session back/forward history and a fresh-pass action. Source committed; iOS testing pending.
- Explore development source: animated book-inspired shelf, eleven built-in categories, saved custom queries, list/reading views and a local uniqueness preference. This preview uses definition token matching, not semantic embeddings. iOS build verification pending.
- In development: measured rare-word candidate tiers, seed frequency metadata, a separate MiniLM evaluation harness, native iOS 26 glass controls and a two-face book animation prototype. New source is not yet verified by an iOS build.
- An independent product specification and incremental development plan in [LEXUNE.md](LEXUNE.md).

The initial app and learning features are inherited from upstream. Rotation, notification scheduling and the lexical pipeline are lexūne additions. Richer lexical enrichment, cross-pool semantic links, curated discovery expansion, coordinated recommendations and the complete lūtera visual identity remain development targets.

## Development

Work from Windows or macOS. The XcodeGen project retains its original internal target names for now to avoid breaking working build infrastructure.

```powershell
git clone https://github.com/xaniess/lexune.git
cd lexune
```

Run **lexune iOS preflight tests** to validate the unit suite without packaging an IPA. When ready for a device build, run the **lexune iOS proof of concept** workflow manually under [Actions](https://github.com/xaniess/lexune/actions). Download the IPA artifact, extract it, and sign/install through Feather with your UDIDRegistrations certificate. Preserve the widget extension and check the shared App Group after signing. The build artifact is not device-signed; a successful build is not evidence that device installation or widget synchronization works.

No public release is planned at present.

## Credits

lexūne uses [A New Word Every Day](https://github.com/lukefwalton/a-new-word-every-day) by Luke F. Walton as its initial native foundation (MIT). Its original English seed corpus is CC0. Other bundled resources have their own licenses; see [LICENSE](LICENSE), [NOTICE](NOTICE) and [upstream technical notes](docs/prior-art-and-licensing.md).

We retain attribution while building an independent product. See [LEXUNE.md](LEXUNE.md) for the development principles and roadmap.
