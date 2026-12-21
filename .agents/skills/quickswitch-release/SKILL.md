---
name: quickswitch-release
description: Prepare a QuickSwitch version and GitHub release notes, validate the candidate, and publish or retry the final macOS release when authorized. Skip ordinary development and documentation-only changes.
---

# QuickSwitch release

Run commands from the repository root. Preparing a release does not authorize pushing it. When the user asks to publish, complete the final push and verify the release in the same task when possible.

## Prepare once

1. Fetch `origin/main` and tags with full history. Compare the latest published GitHub Release, its tag and commit, and any failed or pending runs. If a tag has no published release, investigate that attempt before assigning another version. Never move a tag.
2. Review the complete change since the last release, including staged and local work. Pick the highest applicable bump. Use `major` for breaking changes, `minor` for new compatible features and `patch` for fixes. Classify documentation, instructions, formatting or tests alone as `none`. In that case run `python3 .agents/skills/quickswitch-release/bump.py none`, preserve both release files, use `[skip ci]` and stop before publishing. Keep the first release at `0.1.0`. Reuse an unpublished version for corrections.
3. Write short user-facing Markdown bullets, one per line, in a temporary file outside the repository. Include only this release, without a heading, history or commit list. Replace the example classification and path in the command below. Alternatively, edit `RELEASE_NOTES.md` directly and omit `--notes-file`.

   ```sh
   python3 .agents/skills/quickswitch-release/bump.py patch --notes-file /tmp/quickswitch-notes.md
   ```

   The helper writes `VERSION` and `RELEASE_NOTES.md` locally. It checks `HEAD:VERSION` and the latest version tag, rejects conflicting edits and avoids double bumps when rerun. The script does not stage, commit, tag, push or publish. The app bundle, DMG, ZIP and tag all derive from `VERSION`.

4. Review both files, update the README for changed behavior and run the checks below. Check the DMG and ZIP locally on macOS when available. The packaging script verifies a copy of the app after ejecting the image. Report any missing local verification. The final workflow performs the macOS tests and packaging.

   ```sh
   python3 .agents/skills/quickswitch-release/test_release.py
   python3 .agents/skills/quickswitch-release/bump.py --check
   git diff --check
   swift test
   bash scripts/package.sh
   ```

## Publish and verify

Add `[skip ci]` to every non-release commit. Push those commits separately before the release. Only the final push to `main` should change `VERSION`. Omit the skip marker from the release commit. Include the notes and all intended changes in that push. Recheck the remote branch and respect repository protections. Do not push a tag, start a second run or upload an Actions artifact.

Monitor `.github/workflows/release.yml`. Verify the published `vX.Y.Z` tag resolves to the intended commit, the GitHub Releases body matches `RELEASE_NOTES.md` and both `QuickSwitch-X.Y.Z.dmg` and `QuickSwitch-X.Y.Z.zip` are attached. Confirm the workflow compared the downloaded files with the local build. Link the DMG first. Report the release URL, commit, checks and any remaining issue.

If the build failed before publication, fix the cause and keep the same version. A correction that leaves `VERSION` unchanged needs one manual workflow dispatch on `main` after the final fix. Check that no run is active and that the release is still unpublished first. If the tag already exists at another commit or a draft was left behind, reconcile that state before retrying. Never overwrite a published release.
