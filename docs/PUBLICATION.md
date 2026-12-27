# Publication and redistribution review

Reviewed 2026-12-27 for the 0.0.5 open-source device preview. Source
availability, data redistribution and signed App Store distribution are
separate decisions. This is a project compliance assessment of source notices
and build contents, not a lawyer's opinion or a guarantee of third-party rights.

## Scope and attribution decisions

| Component | Distribution terms and source |
| --- | --- |
| Swift app, vendored design system | Root MIT license, inherited Luke F. Walton notice |
| English seed corpus | Inherited CC0 1.0 grant; original seed provenance retained |
| Japanese seed headwords, readings, levels | Jonathan Waller [JLPT sharing grant](https://www.tanos.co.uk/jlpt/sharing/) allows commercial/noncommercial reuse with credit; original CC BY version unspecified, inherited notice references 4.0; intermediary [MIT deck](https://github.com/jamsinclair/open-anki-jlpt-decks) |
| Open English WordNet | [2025-edition CC BY 4.0 and underlying Princeton terms](https://github.com/globalwordnet/english-wordnet/blob/2025-edition/LICENSE.md), [WNDB license](https://github.com/globalwordnet/english-wordnet/blob/2025-edition/WNDB_License.txt) |
| wordfreq 3.1.1 | [PyPI release](https://pypi.org/project/wordfreq/3.1.1/); [release-era source notice](https://github.com/rspeer/wordfreq/blob/ca7055b667b6fc43a225ab291cc99799bb760db5/NOTICE.md) (source pyproject declares 3.1.1); code Apache 2.0, statistical data CC BY-SA 4.0 and source-specific credits |
| Dictionary/derived compact index | CC BY-SA 4.0 for Lexūne's own protectable selection, arrangement and adaptations; individual inputs keep their terms. No new restrictions or MIT relabeling of third-party data. |
| MiniLM Core ML package + tokenizer JSON | [Pinned all-MiniLM-L6-v2 model card](https://huggingface.co/sentence-transformers/all-MiniLM-L6-v2/tree/1110a243fdf4706b3f48f1d95db1a4f5529b4d41) Apache 2.0; [nreimers](https://huggingface.co/nreimers/MiniLM-L6-H384-uncased) and [Microsoft](https://huggingface.co/microsoft/MiniLM-L12-H384-uncased) MIT lineage; prominent conversion notice and full texts |
| Fonts | Seven unmodified OFL 1.1 masters, immutable source commits and original individual copyright/reserved-name notices. Verify Git blob hashes on download and in app/widget. |
| FSRS | [py-fsrs v6.3.1 MIT](https://github.com/open-spaced-repetition/py-fsrs/blob/v6.3.1/LICENSE) |

The frequency package is a build-time dependency; raw source corpora and Python
libraries are not shipped. The selected WordNet entries, sense relationships,
frequency values, and dictionary-derived index are transformations. Use
[CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/legalcode)
for Lexūne's applicable adaptation/database rights, including the compact
index as a conservative treatment of derived data. Preserve CC BY, CC0,
Princeton and other source notices for all individual materials; independent
application code remains MIT. CC BY/SA [combination guidance](https://creativecommons.org/faq/#can-i-combine-material-under-different-creative-commons-licenses-in-my-work)
and the [Apache redistribution conditions](https://www.apache.org/licenses/LICENSE-2.0)
inform this separation. The pinned model card is the model grant; there is no
redistribution of its training datasets or evaluation fixtures.

The full texts, source credits including the wordfreq SUBTLEX bibliography,
modification statements, and immutable font references are in
[LegalResources](../WordOfTheDay/LegalResources/ATTRIBUTIONS.txt).
The app exposes them offline in Settings → Licenses & acknowledgements. Both
app and widget carry the reviewed static legal folder; only the app carries
the dictionary and semantic assets.

## Public preview gate

Public Actions can publish the extractable, ad-hoc-signed 0.0.5 preview IPA
only after the combined semantic/lexical/native UI and device packaging gates
pass. The package script compares the notices and font blobs against the
reviewed manifest, verifies dictionary and runtime model bytes, checks the
index model pin, verifies widget exclusions, and tests archive integrity.
The IPA is an unencrypted ZIP; recipients can extract the data and index
without technological or contractual restrictions imposed by Lexūne. No
credentials, signing profiles, training data, or raw model fixtures are
published. The temporary public CI artifact expires after seven days.
The manual packaging-only workflow stays private-artifact-only; the full
combined preflight is the public preview publication path.

This review covers the pinned inputs and the above preview distribution
method. If the model, database sources, transformations or fonts change,
review and update their notices/digests before further publication. App Store
signing, DRM/terms and an unrestricted data distribution path require a
separate review; no App Store release is authorized here.

## Source and credential hygiene

- Preserve inherited MIT copyright and notices.
- Keep signing credentials, provisioning profiles, keys and generated
  artifacts out of Git. Public preview artifacts are for personal/device testing.
- Gitleaks scans fetched Git refs and reports only success/failure. A clean
  scan is not proof of absence of personal information; review alerts and
  push protection separately.
- Review historical artifacts and workflow refs; older refs may retain
  outdated behavior. Do not dispatch them as release workflows.

## Status

- [x] Identify pinned source terms and scope the data/model licenses separately.
- [x] Include full upstream attribution/license texts and modification notices.
- [x] Add offline credit UI, immutable font fetch and fail-closed package checks.
- [ ] Verify updated combined simulator tests and actual device archive gate.
- [ ] Test on a physical iPhone; complete signing and widget verification.
- [ ] Review App Store-specific restrictions and distribution before a store release.
