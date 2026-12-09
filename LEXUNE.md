# lexūne / v0.0.1

Personal-use iOS technical proof of concept. No backend, accounts or paid dictionary services. Native SwiftUI; initial upstream UI is deliberately retained. Upstream: https://github.com/lukefwalton/a-new-word-every-day (MIT code; retain LICENSE and NOTICE; English corpus CC0). This kit contains original setup scripts, not a full clone or compiled IPA.

## Windows setup

Requires Git and Python 3. Extract the kit, open PowerShell in the extracted folder and run `py bootstrap.py` (or `python bootstrap.py`). It clones the upstream to a new `lexune` folder, records the upstream revision, changes display name and bundle/group identifiers, sets version 0.0.1, and adds a manually triggered CI workflow. It refuses to overwrite an existing directory. Review the diff. The upstream workflows are preserved but moved out of the active workflows directory. The upstream font download is omitted for the initial build; the upstream system-font fallback is expected to work.

Create an empty **private** repository named `lexune` on GitHub (do not initialize with a README). In PowerShell from the extracted folder:

```powershell
cd lexune
git status
git diff
git add -A
git commit -m "Initialize lexune v0.0.1 proof of concept"
git remote add origin https://github.com/YOUR_USERNAME/lexune.git
git push -u origin main
```

In GitHub Actions select `lexune iOS proof of concept`, click Run workflow, then download the `lexune-ipa` artifact if the job succeeds. Extract the IPA from the artifact ZIP. GitHub private-repo macOS runner minutes count toward your quota; check your usage limits. Do not add Apple credentials to GitHub.

## Install and verify

Use official SideStore instructions at https://docs.sidestore.io/docs/installation/prerequisites and https://docs.sidestore.io/docs/installation/install . Keep the widget extension during installation. Free signing requires renewal within seven days. Ad-hoc signatures in the artifact are entitlement templates, not installable Apple signatures.

- Launch app; finish calibration, browse new words, save one, relaunch and verify it persists.
- Add a home-screen and lock-screen widget; confirm the displayed word and tap-to-open.
- Change theme or difficulty and check widget updates. Star from widget, then verify it appears in the app. If this fails, investigate the app-group entitlement remapping and shared defaults; do not mark the proof of concept successful merely because the app launches.
- Check persistence after a SideStore refresh; no need to change iOS version.

## Next milestone

Add a configurable local notification scheduler with pending-request limit and deep links, configurable widget timelines (best effort), continuous discovery improvements, and lexune design language. These are not implemented by this kit. Keep the original dictionary until the installation path is verified. No public release planned.

## Limitations

The script and YAML are starter scaffolding only. The original repository was inspected via public source pages, not cloned or compiled in the authoring environment. The workflow has not been run, and SideStore's treatment of shared App Groups needs real-device verification. If the sideloader rewrites the group identifier, the Swift shared-store lookup must be adjusted to match the provisioned value. Existing upstream display strings or app icons may still need replacement. Keep GitHub repository private; no publishing action is included.


Upstream commit: `e1788220ab6584047b06e816ad6e25076e095305`
