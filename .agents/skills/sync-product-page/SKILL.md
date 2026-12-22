---
name: sync-product-page
description: Check the QuickSwitch listing on projects.devlin.ph for UI or shortcut changes. Refresh the page after a verified macOS release, a settings screenshot refresh, or a request to sync the product page.
---

# Sync the QuickSwitch product page

Use the latest published QuickSwitch release for [the product page](https://projects.devlin.ph/apps/quickswitch). During release preparation, review prospective changes locally and wait for publication before advertising features.

## Check the published app

1. Reuse the [release checks](../quickswitch-release/SKILL.md) when available. For a standalone sync, resolve the latest stable GitHub release in `iamdevlinph/macos-app-switch`. Verify its tag against `VERSION` and the uploaded, nonempty DMG. Compare its release notes, tagged README and relevant sources with the live page.
2. Check the Dock modifier and Finder binding in `Sources/QuickSwitch/AppController.swift` and `Shortcuts.swift`. Check repeat presses, saved preferences, the Accessibility prompt and fallback in `WindowCyclingPreferences.swift`, `AppController.swift` and `SettingsView.swift`. Keep the examples accurate for both Automatic and Manual shortcuts.
3. Inspect `QuickSwitch-Automatic.png` and `QuickSwitch-Manual.png` on the public `screenshots` branch. The release job sets `QUICKSWITCH_SCREENSHOTS` and runs `scripts/package.sh`, which launches the installed copy with `--capture-settings` and sample bindings. The job can retain older images if capture fails. Verify the visible version and controls. Report any stale images and keep the last good samples until replacements are available. Never use personal settings.

## Change only what drifted

- Read the current default branch of `iamdevlinph/projects.devlin.ph` and its project instructions. Locate the `quickswitch` entry in `src/data/apps.json`, rendered by `src/pages/apps/[slug].astro` and linked from `/#apps`. Preserve the existing design, other apps and unrelated changes.
- Update affected descriptions, example keys, labels, alt text, requirements, installation steps and help links. Match `public/apps/quickswitch.svg` to the tagged `Resources/AppIcon.svg` if the icon changed.
- Keep the two public screenshot URLs on the `screenshots` branch. They update in place. Check both image dimensions and maintain the correct aspect ratios. Keep `QuickSwitch-{version}.dmg` unless asset naming changes. The site's `src/lib/app-release.ts` resolves the current installer, size and notes. Preserve the GitHub Releases fallback.
- If the page is accurate and the links work, report that it is current. Skip empty commits, version-only site edits and redundant deploys.

## Verify and publish

For site edits, use the site's Node and pnpm versions from `.nvmrc` and `package.json`. Run `pnpm install --frozen-lockfile` as needed, `pnpm build` and `git diff --check`. Review the rendered page at desktop and phone widths. Switch examples, open both images, and test the Apps listing, source, install help, DMG and release notes links.

With site publication authorized, recheck the destination branch, publish only the site changes through its existing deployment process, and verify the live page. Report the release tag, page URL, any site commit and any outstanding verification. Keep a site-only correction independent of QuickSwitch's release. Leave `VERSION`, `RELEASE_NOTES.md`, tags and workflows alone. Never dispatch another macOS run for a page update.
