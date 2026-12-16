# lexūne
## Visual specification and SwiftUI implementation plan
Revision 2 · planned v0.0.5

### Direction
A white, editorial vocabulary companion with deep crimson accents and genuine native Liquid Glass. Monkey Taps is a reference for the immediate, uncluttered word experience, not a source of assets, branding, layouts to copy verbatim, or code. Apply the shared lūtera Design Lab principles: dominant subject, negative space, optical alignment, restrained typography, coherent iconography, meaningful motion, and platform-native material testing. No decorative numbering, emoji, em dashes, redundant cards, or generic dashboard treatment.

### Design tokens
| Token | Light value | Role |
|---|---|---|
| paper | #FFFFFF | Main reading surface |
| porcelain | #FAF8F7 | Quiet secondary surface |
| ink | #181312 | Primary text |
| mutedInk | #6B5C59 | Secondary text |
| crimson | #8A0001 | Active state and intentional emphasis |
| crimsonPressed | #6F0001 | Solid pressed fallback |
| roseWash | #F6EAEA | Quiet selection |
| rule | #E9DEDA | Fine separators |

Light is the reference appearance. Keep existing theme preferences intact during migration. Dark mode, if retained, needs a separate accessible palette (do not put raw crimson on near-black). Use semantic colors rather than hard-coding screen-specific values. Do not force white text over translucent crimson glass without checking contrast.

Typography: prototype with the already available Newsreader for editorial words and definitions, Inter for controls and metadata. Both are provisional, not universal lūtera fonts or finalized user choices. Inspect actual font registration and glyph support (including ū and Japanese fallback). Word hero 52–64 pt nominal, definitions 22–26 pt, interface 15–17 pt, metadata 12–13 pt. Scale with Dynamic Type; long words wrap or scale sensibly rather than clip. Center visual mass, not simply frame bounds. Controls have at least 44pt touch targets. Use an 8pt base rhythm, 24–28pt page margins, quiet hairline rules, and generous flexible reading space. No gratuitous panel borders. Prefer coherent SF Symbols initially for native controls; any custom icons must follow shared Kubai/Morphicons-inspired geometry and consistent optical weight. No decorative morphs.

### Liquid Glass
Use Xcode 26 or newer with an iOS 26 SDK. Keep iOS 17 minimum deployment target. Gate new APIs with #available(iOS 26.0, *); use thin material or opaque accessible surfaces on older releases. Do not enable UIDesignRequiresCompatibility. Adopt native TabView, toolbar and search first. Use .buttonStyle(.glass) for floating controls and .glassProminent only where needed; use glassEffect(.regular.interactive(), in: .capsule) and GlassEffectContainer for custom floating clusters. Keep reading content opaque; avoid glass on every card, nested glass, fake specular rims, and expensive continuous animated blur. Let system accessibility preferences guide material behavior, with solid fallback for custom surfaces when Reduce Transparency is enabled. Respect Reduce Motion; no elastic bounce or layout shifts from changing icon states. Test actual effects on device, not just a static mockup. Widgets use WidgetKit containerBackground and system rendering modes, not custom app Liquid Glass APIs.

### Screen-by-screen implementation
1. Foundation: create lexūne semantic color/type/spacing tokens and an availability-aware glass control style. Audit existing LFW theme and font configuration. Maintain existing preferences, shared App Group and internal target names. Set the new default only for fresh installs or through an explicit preset. Fix font fetching before XcodeGen in both build workflows; inspect SDK/version using xcodebuild -version and -showsdks. Select a supported Xcode 26 installation on macos-15 rather than rely on the default.
2. App shell (App/RootView.swift, TabBarAppearance): retain native TabView and four destinations (Discover/Today, Explore, Practice, Settings). On iOS 26 remove old appearance overrides that flatten native glass. Keep existing fallback for older iOS. Tint active tab crimson. Preserve deep-link routing and onboarding state.
3. Discovery (Features/Today/TodayView.swift): full white canvas, restrained wordmark, centered typographic composition, definition, quiet metadata. Make pronounce/save an optically centered floating glass cluster. Keep vertical up/down browsing and accessible Previous/Next. Assessments are optional and visually secondary; state is signaled with text/icon as well as color. No forced save from browsing. Preserve focused-word behavior, multilingual paging and session history. Handle large text and long definitions without gesture conflicts. Use subtle directional fade/translation (about 150–220 ms) with reduced-motion alternative.
4. Explore (replaces the Lexicon tab; reuse Features/Lexicon lookup and details): white editorial category index with native search for words, categories, feelings and phrases. Built-in categories plus saved custom searches; show ranked meaning matches in a list or swipeable reading view. Use serif headwords, fine separators, clear empty/error states, matched definitions and quiet attribution. Glass belongs in navigation and action controls only. Do not pretend unreviewed candidates support saving/FSRS or cross-pool relations. Preserve direct prefix lookup and read-only database semantics. See [Explore specification](docs/EXPLORE.md) for retrieval and acceptance criteria.
5. Practice: retain FSRS, saved words, review scheduling and grading. Editorial list and calm study card, no decorative progress dashboard. Clearly distinguish selected grades and due state. Native glass navigation, solid or glass-prominent confirmation where appropriate.
6. Settings and onboarding: use native Form, pickers, toggles and stepper controls. Group widget appearance/rotation, notifications, difficulty, language, typography, credits. Preserve permission behavior and existing settings. Onboarding becomes a short editorial introduction and existing calibration; no account gate. Do not redesign system permission prompts.
7. Widgets (Shared/WordWidgetView.swift and WordWidget): use white/crimson editorial preset, fit definition by family, preserve interactive save, exact-word URLs, schedule and shared theme. Accessory widgets respect system monochrome/tint modes and legibility. No app-style floating glass inside widget.
8. App icon: separate exploration after core screens; proposed lowercase lexūne monogram or minimal typographic mark, white/crimson; no claim of approved final artwork.

### Acceptance gates before another IPA
- Build with an explicit SDK supporting Liquid Glass. Availability guards compile for iOS 17.
- Run lexical and Swift unit preflight, including browsing state, rotation, notification planning, lookup and existing FSRS tests. Fix failures before packaging.
- Inspect actual simulator screenshots at normal and compact sizes, large Dynamic Type, long words, light/dark appearance, reduced motion/transparency. Native visual checks are required; static mockups do not prove Liquid Glass fidelity.
- Verify gestures do not interfere with scrolling, language paging or controls; tap targets and optical centering remain stable across states.
- Preserve dictionary data, IDs, saved words, preferences, notifications, widget links, signing and App Group configuration.
- On physical iOS 26.2 device after Feather signing, verify native glass, notification delivery and home/lock-screen widget behavior. No device OS upgrade required by design.
- No new IPA until implementation and preflight are ready. This document defines direction and implementation tasks; it does not claim that the UI has been implemented or tested.

### References
- Apple: https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass
- Apple: https://developer.apple.com/documentation/SwiftUI/Applying-Liquid-Glass-to-custom-views
- Runner inventory: https://github.com/actions/runner-images/blob/main/images/macos/macos-15-arm64-Readme.md
- Shared lūtera Design Lab revision 4 principles, as discussed in the project; product-specific palette above supersedes the shared reference colors.


### Revision 3 implementation batch (2026-12-13)

The `feat/crimson-editorial` branch builds on the green source baseline
`9441186` and its documentation commit. Main remains unchanged pending
preflight. New installs with no stored theme receive Newsreader + Lexūne
Paper (white, #8A0001 accent, #181312 ink); an explicit Settings preset
applies the same choice for existing installs without silently overwriting
their saved appearance. Lexūne Crimson is an optional inverse palette,
also selectable per widget. The original family defaults and palette
serialization remain compatible.

Discover now has centered vocabulary, a small wordmark, glass pronunciation
and bookmark buttons, neutral assessment choices, a larger editorial
definition, and a scroll fallback for compact or accessibility layouts.
Inter is used for selected interface roles. Onboarding uses an independent
theme-aware scaffold; the calibration and language flow are retained.
Explore and dictionary details use the selected editorial typeface; book
covers use Newsreader and simple layered page-edge details. Widgets share
the new palettes and use restrained, flat reading surfaces for the editorial
themes, with the existing timeline, interactive intent and links unchanged.
Practice and Settings inherit the theme; the review close action uses glass.

The manual preflight on this branch runs the Python and Swift unit suites
then an editorial screenshot smoke test (Discover, Practice, Explore,
Explore results, Settings). Exported simulator attachments are retained as
the lexune-visual-review artifact. This is a review aid, not proof of
accessibility, animation fidelity, or physical widget/notification behavior.

No IPA has been built. The new Swift changes and screenshot workflow have
not yet run on Xcode. Device layout, contrast, real Liquid Glass and motion
still require inspection. Full physical Book Flip, app icon, persistent
reading position, semantic retrieval, and unified discovery remain open.


### Revision 4: personal collections (source, pending preflight)

Collections replaces the user-facing Practice tab; FSRS review remains an
optional action within Collections. Hearts and bookmarks are independent.
Bookmarking saves immediately, then opens a native filing sheet with
multi-collection membership, creation and explicit removal. Closing the sheet
leaves the bookmark intact. Favorites, All saved and Unsorted are automatic
views. Deleting a collection or removing membership does not delete a bookmark.
Removing a bookmark globally removes its memberships and its existing review
schedule, but retains the heart. "New to me" and widget saves retain their
existing auto-save behavior and appear in All saved/Unsorted.

Seed bookmarks retain the existing starredIDs storage and FSRS semantics.
Dictionary-only entries can now be saved or hearted in Explore detail/reading
views; their stable references are stored separately, and they do not enter
FSRS or automatic discovery. All collection state remains local to the shared
store. Dictionary-only references resolve against the current bundle by ID.
No data migration or public release is required. Existing saved review words
remain accessible. The current Anki export is limited to review-eligible words.

Added collection state and AppModel tests and a UI filing smoke test. Updated
the screenshot test for the new tab and bookmark sheet. Native layout, widget
cross-process state, and compilation at the new head remain unverified. The
previous editorial preflight at cccbddb was green (214 Swift unit tests, 13
Python tests and visual smoke test). Main is unchanged and no IPA was packaged.
This batch focuses on the requested collection feature; other visual audit
items, semantic search and physical Book Flip refinement are still open.


### Revision 5: editorial refinement (2026-12-14)

Follow-up on the native screenshot audit and Collections implementation.
The editorial Discover word settles at variable weight 400, with lighter
wordmark, metadata, and part-of-speech. Added an optional weight override
to the existing typography resolver; other role defaults remain unchanged.
Pronounce, heart, and bookmark share a native regular Liquid Glass capsule
with independent 44pt controls, and a solid system surface fallback for
older iOS or Reduce Transparency. Heart/bookmark behavior remains independent.

Category volumes open in horizontal reading mode by default; direct searches
retain list-first results. The compact reading/list and search-preference
controls replace the full-width slider on results. Uniqueness is still
locally adjustable and applied explicitly for the current search. Its
global Explore setting is available from a separate compact sheet.
Reading pages show the matched sense, part of speech, attribution, and
collection actions; the page gutter is visual, not a physical page curl.
The engine remains lexical, not semantic. No new corpus or ranking behavior.

Book covers and spines now have layered boards, fore-edge shading,
binding highlights, and lighter typography. This remains a tap-selectable
perspective animation with animated width, not yet continuous 3D Book Flip.
Personal collection rows receive stable miniature book covers with colors
derived from their UUID; these are not user-customizable yet. Review is
secondary below the personal library, and the bookmark filing field supports
keyboard submission. Existing saved words and review schedules are retained.

The updated screenshot smoke test covers Discover, Collections with a custom
volume, Explore, the reading view, Settings, bookmark filing, search
preferences, and list view. The independent favorite/collection filing test
also remains enabled. Native rendering, text clipping, motion, and the new
tests need the next Xcode preflight. Last verified source is still cccbddb;
the new work is on feat/crimson-editorial only. No IPA packaging or merge.
App icon, physical page turn, full Book Flip interaction, semantic retrieval,
and global discovery/notification uniqueness remain open.


### Revision 6: interactive bookshelf and reader; original app icon

Verified predecessor: 4b4121f (run 49716444838): 220 Swift unit tests,
13 Python tests, both UI tests and eight screenshots succeeded. The
bookmark sheet lives in the stable root view to survive keyboard resizing.

The shelf uses fractional selection progress driven by horizontal drag.
Neighboring spines and covers rotate continuously and expand into their
layout slots. Tap selection and the All volumes list remain available.
The reader uses a rigid perspective hinge during a horizontal drag, revealing
the adjacent page and shading the outgoing one. Previous/Next buttons
remain available, long definitions scroll vertically, and Reduce Motion
disables perspective motion. This is not a physically deforming page curl.
Reading content is spaced vertically with a minimum page height.
Widget save iconography now matches the bookmark used in the app.

The app icon is an original cream open-book and macron mark on a full-bleed
#8A0001 field. scripts/generate_app_icon.py renders opaque RGB PNGs for
every existing asset slot using only the Python standard library. Both CI
build paths and scripts/generate.sh invoke it before project generation.
Raw checked-in legacy PNGs are replaced at generation time; direct XcodeGen
without the generator still uses those legacy files. The visual review
artifact includes the generated 1024px icon.

Two BookMotion XCTest methods cover interpolation, gesture thresholds and
boundaries. The existing screenshot UI test additionally selects neighboring
volumes and advances/returns a reading page. Standalone Linux Swift geometry
assertions passed; new SwiftUI rendering, touch gestures, icon generator
execution in CI and updated UI tests remain unverified. Main is unchanged,
no IPA generated. Semantic retrieval, wider obscure vocabulary, unified
discovery, and physical-device verification are still outstanding.
