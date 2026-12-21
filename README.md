<p align="center"><img src="Resources/AppIcon.png" width="116" alt="QuickSwitch icon"></p>

# QuickSwitch

QuickSwitch opens, switches to, or hides Mac apps using keyboard shortcuts. It runs in the menu bar on macOS 14 or later, on Apple silicon and Intel. It uses SwiftUI, AppKit and system frameworks with no third-party runtime dependencies.

## Install

1. Quit Snap and any running copy of QuickSwitch. If Snap starts at login, turn that off so it won’t claim the same shortcuts.
2. Download **QuickSwitch-X.Y.Z.dmg** from [the latest release](https://github.com/iamdevlinph/macos-app-switch/releases/latest) and open it.
3. Drag **QuickSwitch.app** onto **Applications** in the disk image. When updating, choose **Replace** to update the existing app. Your shortcuts are stored separately.
4. Eject **QuickSwitch** in Finder and open **QuickSwitch** from Applications.
5. Try **⌥1** and press it again to hide the app. Enable **Start at login** if desired. If macOS asks for approval, check **System Settings → General → Login Items**.

The DMG and optional ZIP contain the same ad hoc signed app. This private build has no Apple notarization. If macOS can’t verify the developer, see [Apple’s guidance on opening apps safely](https://support.apple.com/102445) or review the source and build locally. Stop if macOS reports damage or malware.

Closing the window keeps shortcuts active. Use the keyboard icon in the menu bar to return to settings. If you hide that icon, open QuickSwitch again from Finder or Spotlight.

## Shortcuts

| Setting | Behavior |
| --- | --- |
| Automatic | ⌥1–⌥9 and ⌥0 select the first ten pinned apps after Finder. Drag Dock icons to rearrange assignments. Spacers, recent apps and unpinned running apps do not count. |
| Modifier buttons | Select a combination of Shift, Control, Option and Command. Deselect all four to disable automatic shortcuts. |
| Manual | Finder starts with ⌥E. Use **+** to choose an app, press a modifier and a key, or press Esc to cancel. Click a shortcut to change it, **×** to clear it or **−** to remove the selected row. |

Both tabs work together. A manual assignment wins if it matches a Dock shortcut. The preview strikes through the overridden position. Keys follow their physical positions, so switching layouts can change the character printed by a key. Clear ⌥E if you use it to type accents.

QuickSwitch registers only assigned combinations globally. It captures a new shortcut locally while its recorder is open. It saves preferences on this Mac and has no telemetry. It reads the Dock’s undocumented `persistent-apps` preference without modifying it. When that preference is unreadable, it retains the last good order and shows a warning. Manual shortcuts still work.

### If Option types a symbol

Check for a warning in QuickSwitch and quit other apps that use the same combination. Failed registrations retry every five seconds. QuickSwitch renews registrations on wake, user session activation and keyboard input source changes. It cannot detect every shortcut intercepted by macOS or another app. If a particular combination still types characters, try adding Control to the modifier selection.

## Build on a Mac

Install Xcode 16 or newer and select its command-line tools. From the repository root, run the following commands.

```sh
swift test
bash scripts/package.sh
open "dist/QuickSwitch-$(cat VERSION).dmg"
```

The script builds both architectures and signs the app locally. It verifies the ZIP, mounts the DMG read-only, checks the Applications link and copies the app into a temporary folder. After ejecting, it verifies the copy’s signature, version, architectures and executable bytes. Run the bundled app to test login behavior. For a manual check, pin two apps and swap them, try a duplicate shortcut, quit and reopen with the menu icon hidden, then test your shortcuts after waking the Mac.

## Release

Use the [QuickSwitch release skill](.agents/skills/quickswitch-release/SKILL.md) to review changes, update `VERSION`, and replace `RELEASE_NOTES.md` with the bullets for that version. The [release workflow](.github/workflows/release.yml) uses that file as the GitHub Releases description.

Put `[skip ci]` on every non-release commit and push those commits separately. The final push to `main` changing `VERSION` runs one macOS job. It runs tests, publishes the DMG and ZIP directly to GitHub Releases for the tested commit and compares both downloads with the local files. No Actions artifact upload or cache is configured. A manual run on `main` is available for retrying an unpublished version.
