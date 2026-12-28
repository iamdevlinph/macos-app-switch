import AppKit

@MainActor
enum ShortcutMenu {
    static func populate(_ menu: NSMenu, plan: ShortcutPlan, failed: Set<KeyChord>, paused: Bool,
                         target: AnyObject, action: Selector) {
        menu.autoenablesItems = false
        menu.removeAllItems()
        if plan.targets.isEmpty {
            menu.addItem(withTitle: "No shortcuts assigned", action: nil, keyEquivalent: "").isEnabled = false
            return
        }

        for (heading, entries) in [("Dock", plan.dockTargets), ("Manual", plan.manualTargets)] {
            guard !entries.isEmpty else { continue }
            if menu.numberOfItems > 0 { menu.addItem(.separator()) }
            menu.addItem(.sectionHeader(title: heading))
            for entry in entries {
                let app = entry.url.deletingPathExtension().lastPathComponent
                var title = "\(entry.shortcut.display)    \(app)"
                if let replaced = entry.replacedDockApp {
                    title += "  (manual override of \(replaced.deletingPathExtension().lastPathComponent))"
                }
                if failed.contains(entry.shortcut.chord) { title += "  (shortcut unavailable)" }
                // Display the chord as text. Menu key equivalents would capture keys a second time.
                let item = menu.addItem(withTitle: title, action: action, keyEquivalent: "")
                item.representedObject = entry
                item.toolTip = entry.url.path
                item.target = target
                item.isEnabled = !paused
            }
        }
    }
}
