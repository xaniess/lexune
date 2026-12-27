<div align="center">

<img src="docs/lexune-mark.svg" alt="lexūne" width="112" />

# lexūne

*Find the words you never knew you needed.*

An offline-first vocabulary companion by **lūtera**.

**SwiftUI · iOS 17+ · No account · No subscription**

</div>

## A library of language

lexūne is built for the moments when ordinary words aren't quite enough.
Discover something new, explore a feeling, or keep a personal collection of
language worth remembering. Your learning and saved words stay on your device.

| Discover | Explore | Collections |
| --- | --- | --- |
| Browse at your own pace, hear pronunciation, and calibrate your level. | Browse themed book volumes, look up words, and adjust the balance between familiar and unusual vocabulary. | Heart words independently of bookmarks, organize saved words, and optionally review them. |

Home and Lock Screen widgets, configurable local notifications, and on-device
review scheduling connect vocabulary to everyday life.

## Development status

lexūne is open-source development software, not a finished App Store release.
The editorial branch has validated native iOS 26 glass controls, collections,
an interactive book-inspired shelf and perspective page turning. iOS 17+
fallbacks remain supported in source; physical-device testing is still needed.

The reproducible development dictionary contains **16,615 English entries**
(1,615 curated seeds and 15,000 dictionary-only candidates). The separate
Japanese seed corpus is also retained. The development device-preview
branch combines the validated bookshelf gestures with optional, offline
hybrid semantic retrieval. Ordinary builds without generated semantic
assets use lexical matching; the integrated preview is not a public release.

[Roadmap](LEXUNE.md) · [Design](DESIGN.md) · [Explore](docs/EXPLORE.md) · [Actions](https://github.com/xaniess/lexune/actions)

## Build locally

On macOS with Xcode 26, XcodeGen and Python 3.12 installed:

```bash
git clone https://github.com/xaniess/lexune.git
cd lexune
bash scripts/lexicon/prepare_app_dictionary.sh
bash scripts/fetch_fonts.sh
python3 scripts/generate_app_icon.py
xcodegen generate
open WordOfTheDay.xcodeproj
```

For signing, use your own Apple Developer team and registered bundle / App Group
identifiers; see `project.local.yml.example` and `scripts/generate.sh`.
The app and widget must share the same registered App Group.

Public CI runs simulator tests and exports visual-review screenshots. The
generated dictionary stays on the runner. The device workflow can validate
compilation and packaging. The combined device-preview preflight may publish
an extractable, ad-hoc-signed preview IPA only after its tests and bundled
license verification pass. See [device preview](docs/DEVICE_PREVIEW.md) and
[publication review](docs/PUBLICATION.md). No Apple-signed device release is
currently provided.

## Roadmap

- Validate offline semantic search for meanings, feelings and thoughts on a physical device
- More rare vocabulary with auditable provenance
- A shared uniqueness preference across discovery surfaces
- Physical iPhone and widget testing
- Public release when ready

## Credits & licensing

lexūne builds on [A New Word Every Day](https://github.com/lukefwalton/a-new-word-every-day)
by Luke F. Walton (MIT). Preserve its copyright and attribution.

Application source is covered by [LICENSE](LICENSE). Vocabulary, fonts and
other third-party resources have separate terms; see [NOTICE](NOTICE),
[the dictionary notice](WordOfTheDay/LexiconResources/LEXICON-NOTICE.txt),
[full bundled credits](WordOfTheDay/LegalResources/ATTRIBUTIONS.txt)
and [publication status](docs/PUBLICATION.md). Public source visibility is
not a blanket license for every generated data artifact.

<div align="center">

*Made for the love of language.*

</div>
