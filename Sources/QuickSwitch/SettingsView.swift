import AppKit
import SwiftUI

@MainActor
struct SettingsView: View {
    @ObservedObject var controller: AppController
    @State private var tab = Tab.automatic
    @State private var selection: UUID?

    private enum Tab { case automatic, manual }

    var body: some View {
        VStack(spacing: 12) {
            Picker("Shortcuts", selection: $tab) {
                Text("Automatic").tag(Tab.automatic)
                Text("Manual").tag(Tab.manual)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 220)
            .onChange(of: tab) { _, _ in controller.cancelRecording() }

            Group {
                switch tab {
                case .automatic: automaticPane
                case .manual: manualPane
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            if let message = controller.notice {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .lineLimit(3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help(message)
            }

            Divider()
            HStack {
                let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                Text(version.map { "QuickSwitch \($0)" } ?? "QuickSwitch")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Quit QuickSwitch") { NSApp.terminate(nil) }
            }
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(width: 500, height: 458)
    }

    private var automaticPane: some View {
        VStack(spacing: 12) {
            GroupBox {
                VStack(spacing: 8) {
                    Toggle(isOn: Binding(
                        get: { controller.launchAtLogin }, set: { controller.setLaunchAtLogin($0) }
                    )) {
                        Text("Start at login").frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Divider()
                    Toggle(isOn: Binding(
                        get: { controller.showMenuBarIcon }, set: { controller.setShowMenuBarIcon($0) }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Show menu bar icon")
                            if !controller.showMenuBarIcon {
                                Text("Open QuickSwitch in Finder to return to settings.")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .toggleStyle(.switch)
                .padding(6)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Launch Dock apps with").font(.headline)
                    HStack {
                        keycap(.shift, "Shift")
                        keycap(.control, "Control")
                        keycap(.option, "Option")
                        keycap(.command, "Command")
                    }
                    if controller.modifiers.isEmpty {
                        Text("Select one or more modifiers to enable Dock shortcuts.")
                            .foregroundStyle(.secondary)
                    } else if controller.dockApps.isEmpty {
                        Text("Pin an app to the Dock to give it a shortcut.")
                            .foregroundStyle(.secondary)
                    } else {
                        let keys = controller.modifiers.symbols
                        Text("\(keys)1 opens the first pinned app after Finder and \(keys)2 opens the second. Press again to hide the active app.")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        dockPreview
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(6)
            }
        }
    }

    private func keycap(_ modifier: Modifiers, _ name: String) -> some View {
        Toggle(isOn: Binding(
            get: { controller.modifiers.contains(modifier) },
            set: { enabled in
                if enabled != controller.modifiers.contains(modifier) {
                    controller.toggleModifier(modifier)
                }
            }
        )) {
            Text("\(modifier.symbols) \(name)").frame(maxWidth: .infinity)
        }
        .toggleStyle(.button)
        .accessibilityLabel(name)
    }

    private var dockPreview: some View {
        let pins = controller.dockApps.prefix(ShortcutPlan.digits.count)
        let plan = ShortcutPlan(dock: controller.dockApps, modifiers: controller.modifiers,
                                manual: controller.bindings)
        return HStack(spacing: 6) {
            ForEach(pins.indices, id: \.self) { index in
                let url = pins[index]
                let digit = String((index + 1) % 10)
                let shortcut = controller.modifiers.symbols + digit
                let overridden = plan.overrides.contains(shortcut)
                let label = overridden
                    ? "A manual shortcut overrides \(shortcut) for \(appName(url))."
                    : "\(shortcut)  \(appName(url))"
                VStack(spacing: 3) {
                    appIcon(url).opacity(overridden ? 0.4 : 1)
                    Text(digit).font(.caption.monospacedDigit()).strikethrough(overridden)
                }
                .frame(width: 34)
                .help(label)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var manualPane: some View {
        VStack(spacing: 8) {
            ScrollViewReader { proxy in
                List(selection: $selection) {
                    ForEach(controller.bindings) { app in
                        appRow(app).tag(app.id)
                    }
                }
                .overlay {
                    if controller.bindings.isEmpty {
                        ContentUnavailableView("No manual shortcuts", systemImage: "keyboard",
                                               description: Text("Use + to choose an application."))
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 8))
                .onChange(of: controller.bindings.map(\.id)) { old, new in
                    if let added = new.first(where: { !old.contains($0) }) {
                        selection = added
                        proxy.scrollTo(added)
                    } else if let selection, !new.contains(selection) {
                        self.selection = nil
                    }
                }
            }
            HStack(spacing: 6) {
                Button(action: controller.addApp) { Label("Add application", systemImage: "plus") }
                    .help("Add application")
                Button {
                    if let selection { controller.removeApp(selection) }
                } label: {
                    Label("Remove application", systemImage: "minus")
                }
                .disabled(selection == nil)
                .help("Remove selected application")
                Spacer()
                Text(controller.recordingID == nil
                     ? "Manual and Dock shortcuts work together."
                     : "Press a shortcut or Esc to cancel.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }
            .labelStyle(.iconOnly)
        }
    }

    private func appRow(_ app: AppBinding) -> some View {
        let name = appName(app.url)
        let recording = controller.recordingID == app.id
        let title = recording ? "Press keys…" : (app.shortcut?.display ?? "Record shortcut")
        return HStack {
            appIcon(app.url)
            Text(name).lineLimit(1).truncationMode(.middle).help(app.url.path)
            Spacer()
            Button {
                selection = app.id
                if recording { controller.cancelRecording() }
                else { controller.record(app.id) }
            } label: {
                Text(title).frame(minWidth: 118)
            }
            .buttonStyle(.bordered)
            .accessibilityLabel(recording ? "Cancel recording for \(name)" : "Record shortcut for \(name)")
            .accessibilityValue(title)
            Button {
                controller.clearShortcut(app.id)
            } label: {
                Image(systemName: "xmark.circle.fill")
            }
            .buttonStyle(.borderless)
            .accessibilityLabel("Clear shortcut for \(name)")
            .help("Clear shortcut")
            .disabled(app.shortcut == nil || recording)
        }
        .padding(.vertical, 4)
    }

    private func appName(_ url: URL) -> String {
        url.deletingPathExtension().lastPathComponent
    }

    private func appIcon(_ url: URL) -> some View {
        Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
            .resizable()
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)
    }
}
