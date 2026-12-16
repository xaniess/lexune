# Public-source publication checklist

The repository is public. Source availability, data redistribution and
signed application releases are separate decisions.

## Source and credential hygiene

- Preserve the inherited MIT license and upstream copyright.
- Keep local Apple signing credentials, provisioning profiles, private keys,
  local configuration and generated artifacts out of Git.
- The preflight runs Gitleaks against all fetched Git refs (full history).
  It reports success or failure only; no raw findings are published.
  A clean scan is not proof that all secrets or personal information are absent.
- Review GitHub's Security / Secret scanning alerts and push protection.
  If a real credential is found, revoke/rotate it first, then address history
  and cached copies. Removing a file in a later commit is not enough.
- The repository's prior public visibility and any old artifacts are not
  reversed by new workflow changes. Review and delete old dictionary and IPA
  artifacts through their workflow runs where appropriate.

## Vocabulary and other third-party resources

The application's MIT license does not relicense third-party data.

| Resource | Terms to preserve |
| --- | --- |
| Original English seed corpus | CC0 1.0, inherited provenance |
| Japanese seed vocabulary | See upstream NOTICE; Jonathan Waller / JLPT data, CC BY lineage |
| Open English WordNet 2025 | CC BY 4.0, plus underlying Princeton WordNet terms |
| wordfreq 3.1.1 | Apache 2.0 code; frequency data includes CC BY-SA 4.0 and other source-specific notices |
| Variable fonts | SIL OFL 1.1 and respective copyright notices |
| FSRS / design-system code | Preserve applicable upstream code notices |

See [NOTICE](../NOTICE) and [dictionary provenance](../WordOfTheDay/LexiconResources/LEXICON-NOTICE.txt).
Before distributing a generated database or IPA, obtain and preserve complete
applicable upstream license texts and notices, verify provenance and
modification statements, and determine the share-alike scope of the derived
database. Decide the distribution license for the applicable derived data
separately from app code. This review is not complete.

## CI and releases

Preflight generates the database on the ephemeral macOS runner, with no
dictionary artifact transfer. Visual-review artifacts contain test UI and icon
images, not a database or app bundle. The device build can compile and package,
but the public repository does not upload its IPA while licensing is unresolved.
Older refs may retain the old workflow behavior; do not dispatch those refs.
Local generation is available for development.

## Outstanding

- [ ] Confirm results of the history scan; review secret scanning settings and alerts.
- [ ] Review existing workflow artifacts and historical refs for exposure.
- [ ] Complete third-party data license review and attribution bundle.
- [ ] Verify the updated CI and merge the editorial changes.
- [ ] Test on a physical device.
- [ ] Approve public binary redistribution only after the data review.
