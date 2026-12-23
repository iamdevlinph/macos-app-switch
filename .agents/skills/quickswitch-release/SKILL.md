---
name: quickswitch-release
description: Prepare a QuickSwitch version and shared GitHub and Sparkle release notes, validate the candidate, and publish or retry the signed macOS update when authorized. Skip ordinary development and documentation-only changes.
---

# QuickSwitch release

Run commands from the repository root. Preparing a release does not authorize pushing it. When the user asks to publish, complete the final push and verify the release in the same task when possible.

## Signing setup

In the repository’s **Settings → Environments**, create `macos-release`, restrict deployments to the `main` branch and add these environment secrets. Check names only with `gh secret list --env macos-release --json name`.

| Secret | Value |
| --- | --- |
| `APPLE_CERTIFICATE_BASE64` | Base64 of the password-protected Developer ID Application `.p12` export, including its private key |
| `APPLE_CERTIFICATE_PASSWORD` | Password used to export the `.p12` |
| `APPLE_ID` | Apple Account email for notarization |
| `APPLE_APP_SPECIFIC_PASSWORD` | App-specific password for `notarytool` |
| `APPLE_TEAM_ID` | Team ID on the Developer ID Application certificate |

Give only the Developer ID signing and notarization step access to Apple credentials. Give only the Sparkle signing step access to the Sparkle private key. Preserve the existing Sparkle key pair across the switch to Developer ID and future certificate renewals. Local builds use ad hoc signing and skip notarization.

The official release uses the public `iamdevlinph/macos-app-switch` repo. Check that the Actions variable `SPARKLE_PUBLIC_KEY` and the Actions secret `SPARKLE_PRIVATE_KEY` are configured before the final push. Inspect names only with `gh variable list --json name` and `gh secret list --json name`, or confirm setup with the maintainer if the connection lacks access. If missing, have the owner run `bash scripts/setup-sparkle.sh` on their Mac with authenticated GitHub CLI. The script creates or reuses the `ph.devlin.QuickSwitch` signing key in Keychain.

Preserve that key and its encrypted backup. Never paste a private key, commit it, or replace it to resolve a signing failure. Installed copies require the original signature. If upgrading Sparkle, verify the upstream SwiftPM checksum and update the version and checksum in both `Package.swift` and the setup script. Keep the bundle identifier and stable public feed URL unchanged.

## Prepare once

1. Fetch `origin/main` and tags with full history. Compare the latest published GitHub Release, its tag and commit, and any failed or pending runs. If a tag has no published release, investigate that attempt before assigning another version. Never move a tag.
2. Review the complete change since the last release, including staged and local work. Pick the highest applicable bump. Use `major` for breaking changes, `minor` for new compatible features and `patch` for fixes. Classify documentation, instructions, formatting or tests alone as `none`. In that case run `python3 .agents/skills/quickswitch-release/bump.py none`, preserve both release files, use `[skip ci]` and stop before publishing. Keep the first release at `0.1.0`. Reuse an unpublished version for corrections.
3. Write short user-facing Markdown bullets, one per line, in a temporary file outside the repository. Include only this release, without a heading, history or commit list. Replace the example classification and path in the command below. Alternatively, edit `RELEASE_NOTES.md` directly and omit `--notes-file`.

   ```sh
   python3 .agents/skills/quickswitch-release/bump.py patch --notes-file /tmp/quickswitch-notes.md
   ```

   The helper writes `VERSION` and `RELEASE_NOTES.md` locally. It checks `HEAD:VERSION` and the latest version tag, rejects conflicting edits and avoids double bumps when rerun. The script does not stage, commit, tag, push or publish. The app bundle, DMG, ZIP, appcast and tag all derive from `VERSION`. The same Markdown bullets appear in GitHub Releases and the signed Sparkle feed. Keep them useful to someone upgrading in the app.

4. Review both files, update the README for changed behavior and run the checks below. Check the DMG and ZIP locally on macOS when available. The packaging script verifies a copy of the app after ejecting the image. Report any missing local verification. The final workflow performs the macOS tests and packaging.

   ```sh
   python3 .agents/skills/quickswitch-release/test_release.py
   python3 .agents/skills/quickswitch-release/bump.py --check
   for script in scripts/*.sh; do bash -n "$script" || exit 1; done
   git diff --check
   swift test
   bash scripts/package.sh
   ```

## Publish and verify

Add `[skip ci]` to every non-release commit. Push those commits separately before the release. Only the final push to `main` should change `VERSION`. Use the exact subject `Release vX.Y.Z` for the release commit without a skip marker. Include the notes and all intended changes in that push. Recheck the remote branch and respect repository protections. Do not push a tag, start a second run or upload an Actions artifact.

Monitor `.github/workflows/release.yml`. The single macOS job embeds the public key, checks the app in both packages and captures the running app with sample shortcuts.

Require Developer ID signatures with secure timestamps and hardened runtime for the app and its nested code. Verify Apple accepted both the app and DMG, their stapled tickets validate and Gatekeeper accepts the DMG and the app from each package. Stop on any failure. Only then sign the final ZIP and appcast with the Sparkle private key. Verify both Sparkle signatures, the bundle identifier, version, notes, ZIP size and download URL before publication.

After publication, verify the following.

- The `vX.Y.Z` tag resolves to the tested commit and the release body matches `RELEASE_NOTES.md`.
- The job downloaded `QuickSwitch-X.Y.Z.dmg`, `QuickSwitch-X.Y.Z.zip` and `appcast.xml` and compared them with the local build. Check the public `https://github.com/iamdevlinph/macos-app-switch/releases/latest/download/appcast.xml` also returned the same signed feed.
- Open the Automatic and Manual images on the `screenshots` branch to verify the README captures are readable. A screenshot-only fix uses `[skip ci]` and does not require republishing a release.

After a successful release or screenshot refresh, follow [sync-product-page](../sync-product-page/SKILL.md). Reuse the verified tag and images. Report the page status separately, including any remaining mismatch. A site failure does not invalidate the release or warrant a retry of the macOS job.

Link the DMG first. Report the release URL, commit, checks and any remaining issue. Users on v0.2.0 or earlier need one manual upgrade before automatic updates work. Upgrading from an ad hoc build to v0.5.0 or later may require granting Accessibility access again.

If the build failed before publication, fix the cause and keep the same version. For a correction that leaves `VERSION` unchanged, use one manual workflow dispatch on `main` after the fix with `[skip ci]`. If dispatch is unavailable, push the final correction with the exact subject `Retry release vX.Y.Z` without a skip marker instead. Check that no run is active and that the release is still unpublished first. If the tag already exists at another commit or a draft was left behind, reconcile that state before retrying. Never overwrite a published release.
