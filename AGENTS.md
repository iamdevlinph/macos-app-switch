# QuickSwitch

- Keep the native macOS utility focused on Automatic and Manual shortcuts. Keep preferences local and avoid collecting typed content.
- Add `[skip ci]` to every commit that does not need a build. Push those commits separately from the final release.
- Use [.agents/skills/quickswitch-release/SKILL.md](.agents/skills/quickswitch-release/SKILL.md) for releases. Only the final release commit on `main` changes `VERSION` and triggers a build. Update `RELEASE_NOTES.md` in that commit and omit the skip marker.
- Test locally. Use one macOS release job, no Actions artifacts or caches, and upload the DMG, ZIP and signed Sparkle appcast directly to GitHub Releases. Keep signing secrets out of source, logs and chat. Publish only sample-data screenshots to the screenshots branch with `[skip ci]`.
