# lexūne

*Find the words you never knew you needed.*

A personal vocabulary companion by lūtera. Discover expressive, useful language throughout the day, without a subscription, account or cloud service.

**Personal-use development • iOS 17+ • Offline-first**

## Direction

lexūne is being built around a personal lexicon, not just a word of the day. The goal is to connect active browsing, home and lock screen widgets, and configurable word notifications to a single learning experience.

## What's here today

- Native SwiftUI app with an offline seed corpus, difficulty calibration and continued word exploration.
- Home and lock screen widgets, saved words, on-device pronunciation, and FSRS review.
- An automated macOS build workflow producing an IPA for personal signing.
- In development for v0.0.2: configurable widget rotation (1, 3, 6, 12 or 24 hours), with exact-word links. Source committed; iOS build and device verification pending. Local word notifications (1–8 per day, configurable waking hours) are also in development.
- An independent product specification and incremental development plan in [LEXUNE.md](LEXUNE.md).

These baseline features are inherited from the upstream project. The expanded dictionary, semantic exploration, coordinated recommendations, notification scheduling and lūtera visual identity are development targets, not completed features.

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
