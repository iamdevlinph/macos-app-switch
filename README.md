<p align="center"><img src="Resources/AppIcon.png" width="116" alt="QuickSwitch icon"></p>

# QuickSwitch

QuickSwitch lets you open Mac apps, switch between their windows and hide them with keyboard shortcuts. It runs in the menu bar on macOS 14 or later, on Apple silicon and Intel. The app uses SwiftUI and AppKit, with [Sparkle](https://sparkle-project.org/) for updates.

## Why QuickSwitch?

[Snap](https://apps.apple.com/us/app/snap/id418073146?mt=12) by Indragie Karunaratne inspired QuickSwitch’s Dock shortcuts. On my Mac, pressing Option and a number in Snap sometimes typed a special character instead of switching apps. I couldn’t find an open-source release of Snap to investigate the problem, so I built QuickSwitch as an [open-source alternative](LICENSE) that anyone can inspect, fix and maintain.

## Screenshots

| Automatic shortcuts | Manual shortcuts |
| --- | --- |
| <img src="https://raw.githubusercontent.com/iamdevlinph/macos-app-switch/screenshots/QuickSwitch-Automatic.png" width="472" alt="Automatic settings with Option selected for Dock shortcuts and the app icon preview enabled"> | <img src="https://raw.githubusercontent.com/iamdevlinph/macos-app-switch/screenshots/QuickSwitch-Manual.png" width="472" alt="Manual settings in dark mode with example shortcuts for Finder, Mail, Notes and Terminal"> |

Captured from the running Mac app with sample shortcuts.

## Install

1. Quit any running copy of QuickSwitch. If you use Snap, quit it and disable its login item to avoid shortcut conflicts.
2. Download **QuickSwitch-X.Y.Z.dmg** from [the latest release](https://github.com/iamdevlinph/macos-app-switch/releases/latest) and open it.
3. Drag **QuickSwitch.app** onto **Applications** in the disk image. When updating, choose **Replace** to update the existing app. Your shortcuts are stored separately.
4. Eject **QuickSwitch** in Finder and open **QuickSwitch** from Applications.
5. Allow Accessibility access when prompted to enable window switching. Try **⌥1** to open the first pinned app after Finder. Press again to switch windows or hide the app if it has just one window.

To start QuickSwitch automatically, enable **Start at login**. If macOS asks for approval, check **System Settings → General → Login Items**.

Starting with v0.5.0, both downloads contain the same app, signed with Developer ID and notarized by Apple. If you upgrade from an earlier release, macOS may ask you to allow QuickSwitch again in **System Settings → Privacy & Security → Accessibility**.

Closing the window keeps shortcuts active. Use the overlapping tiles marked ⌥ in the menu bar to return to settings. A warning triangle appears when something needs attention. If you hide that icon, open QuickSwitch again from Finder or Spotlight.

Choose **About QuickSwitch** in the menu bar or open the **About** tab in Settings to see the app icon, current version and links to **Project Website**, **GitHub Repository** and [@iamdevlinph](https://github.com/iamdevlinph).

## Updates

**Coming from v0.2.0 or earlier?** Install v0.3.0 or later from the DMG once. Choose **Replace** when Finder asks. Your existing shortcuts carry over.

QuickSwitch checks GitHub for new releases daily by default. Sparkle verifies the signed feed and ZIP, downloads updates in the background and normally installs them when QuickSwitch quits. You may be asked to relaunch or approve installation. Turn off **Automatic updates** in **Settings → Automatic** to manage updates manually.

To check now, choose **Check for Updates…** below the version in **About QuickSwitch** or **Settings → About**. The same command is available in the menu bar and **Settings → Automatic**. When an update is ready, the command changes to **Install Update…**.

## Shortcuts

| Setting | Behavior |
| --- | --- |
| Automatic | ⌥1–⌥9 and ⌥0 select the first ten pinned apps after Finder. Drag Dock icons to rearrange assignments. Spacers, recent apps and unpinned running apps do not count. |
| Modifier buttons | Select a combination of Shift, Control, Option and Command. Deselect all four to disable automatic shortcuts. |
| Manual | Finder starts with ⌥E. Use **+** to choose an app, press a modifier and a key, or press Esc to cancel. Click a shortcut to change it, **×** to clear it or **−** to remove the selected row. |

To hide the icon that appears when switching apps, turn off **Show app icon preview** in **Settings → Automatic**. QuickSwitch remembers this choice on your Mac. The preview is on by default and shows the destination app for about 0.6 seconds. It ignores clicks, leaves keyboard focus with your apps and skips the fade when Reduce Motion is on.

Automatic and Manual shortcuts work together. When a manual assignment overrides a Dock shortcut, QuickSwitch shows a warning.

Keys follow their physical positions, so switching layouts can change the character printed by a key. Clear ⌥E if you use it to type accents.

QuickSwitch registers only assigned combinations globally. It captures a new shortcut locally while its recorder is open. It saves preferences on this Mac and has no telemetry. It reads the Dock’s undocumented `persistent-apps` preference without modifying it. When that preference is unreadable, it retains the last good order and shows a warning. Manual shortcuts still work.

### Check or pause shortcuts

Open **Shortcuts** in the QuickSwitch menu bar menu to see what each key opens. The list refreshes when you open it. Dock shortcuts appear in order from 1 through 0, followed by your other manual shortcuts. If a manual shortcut takes over a Dock position, its entry names the app it replaced. You can click an entry even if another app has claimed its key combination.

Choose **Pause Shortcuts** to give the keys back to other apps while you type accents, play a game or use a remote desktop. The menu bar icon changes to a pause symbol. You can edit your shortcuts while paused. Choose **Resume Shortcuts** in the menu or Settings to use the latest assignments. Quitting and reopening QuickSwitch also ends the pause.

### Cycle through application windows

Window cycling is on by default for both Dock and manual shortcuts. Updates preserve your saved choice. Turn off **Cycle through application windows** in **QuickSwitch Settings → Automatic** if you prefer to hide the active app on every repeat press.

QuickSwitch asks for Accessibility access the first time you open its settings if you haven’t already made a choice. You can grant access later in **System Settings → Privacy & Security → Accessibility**. QuickSwitch uses this permission to identify and raise the active app’s windows. It doesn’t read window titles or contents.

With cycling enabled, a repeat press leaves the app visible if QuickSwitch loses access or can’t identify its windows. Check the warning in QuickSwitch Settings. You can still switch between apps. Once access returns, the next shortcut can cycle windows again.

For example, pin your browser immediately after Finder and open two separate browser windows. From another app, press **⌥1** to bring the browser forward, then tap **1** again while holding **⌥** to switch windows. Keep tapping to wrap around. A manual shortcut assigned to the browser works the same way.

QuickSwitch cycles through standard windows the app exposes to macOS Accessibility. It skips minimized windows and leaves browser tabs alone. With one eligible window, pressing again still hides the app. Some apps and full-screen windows on other Spaces may limit which windows can come forward.

### If window cycling stops

Try **⌥E** with two separate Finder windows open and unminimized on the same desktop. If Finder cycles, check the other app’s windows. If several apps are affected, check **QuickSwitch Settings → Automatic** for a warning. The cycling switch controls your preference. macOS manages Accessibility access separately.

If QuickSwitch is already enabled in **System Settings → Privacy & Security → Accessibility**, quit and reopen QuickSwitch first. If that fails, remove QuickSwitch from the Accessibility list, quit QuickSwitch, add the copy in **Applications** back to the list and reopen it.

### If Option types a symbol

Check for a warning in QuickSwitch and quit other apps that use the same combination. Failed registrations retry every five seconds. QuickSwitch renews registrations on wake, user session activation and keyboard input source changes. It cannot detect every shortcut intercepted by macOS or another app. If a particular combination still types characters, try adding Control to the modifier selection.

## Build on a Mac

Install Xcode 16 or newer and select its command-line tools. From the repository root, run the following commands.

```sh
swift test
bash scripts/package.sh
open "dist/QuickSwitch-$(cat VERSION).dmg"
```

Local builds use ad hoc signing, skip notarization and omit the updater controls unless you set `SPARKLE_PUBLIC_KEY`. Building and testing never require a private key.

The script builds both architectures, bundles the pinned Sparkle framework and signs the app locally. It verifies the ZIP, mounts the DMG read-only, checks the Applications link and copies the app into a temporary folder. After ejecting, it verifies the copy’s signature, version, architectures and executable bytes.

Run the bundled app to test login behavior. For a manual check, pin two apps and swap them, try a duplicate shortcut, quit and reopen with the menu icon hidden, then test your shortcuts after waking the Mac. Switch quickly between a Dock app and a manual shortcut. Check that only the latest icon remains and that you can type in the destination app while it is visible.

Compare **Shortcuts** with the Dock, override a number key in Manual and click the updated entry. Pause, rearrange the Dock and check that typing the shortcut reaches the active app. Resume from Settings and confirm the new order. Disable the app icon preview and verify that the preference survives a relaunch.

With two Finder windows and two windows of a pinned app open, test cycling before and after sleep using both shortcuts. Check that switching away during a slow request leaves the new app in front. Revoke Accessibility access and confirm repeated presses leave both apps visible with a warning in QuickSwitch. Restore access and check that cycling resumes without toggling the preference. Close one window and verify the single-window app still hides. Disable cycling and verify a repeat press hides an app with multiple windows.

## Release

The maintainer runs `bash scripts/setup-sparkle.sh` once on a Mac signed into GitHub CLI. This creates or reuses the QuickSwitch signing key in the login Keychain, sets the Actions variable `SPARKLE_PUBLIC_KEY` and stores `SPARKLE_PRIVATE_KEY` as an Actions secret. Keep an encrypted backup and retain the same Sparkle key when changing Apple signing certificates.

Use the [QuickSwitch release skill](.agents/skills/quickswitch-release/SKILL.md) to update `VERSION` and `RELEASE_NOTES.md`. The [release workflow](.github/workflows/release.yml) uses the same notes for GitHub Releases and Sparkle.

Put `[skip ci]` on every non-release commit and push those commits separately. The final push to `main` changing `VERSION` with the subject `Release vX.Y.Z` runs one macOS job. It tests the app, captures the settings windows and uses the `macos-release` environment to sign and notarize the app and DMG. Sparkle signs the final ZIP and `appcast.xml`. The job publishes all three files directly to GitHub Releases, verifies the downloads and refreshes the screenshots on the `screenshots` branch. There are no Actions artifacts or caches. Retry an unpublished version with a manual run on `main` or a correction titled `Retry release vX.Y.Z`.

## License

Copyright © 2026 iamdevlinph.

QuickSwitch is licensed under the [GNU General Public License, version 3 only](LICENSE) (`GPL-3.0-only`). Each [GitHub release](https://github.com/iamdevlinph/macos-app-switch/releases) includes a source archive for that version.

The app bundle includes [Sparkle’s license](https://github.com/sparkle-project/Sparkle/blob/2.11.0/LICENSE).
