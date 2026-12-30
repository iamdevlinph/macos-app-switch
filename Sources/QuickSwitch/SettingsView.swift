import AppKit
import SwiftUI

@MainActor
struct SettingsView: View {
    enum Tab { case automatic, manual, about }

    @ObservedObject var controller: AppController
    @State private var tab: Tab
    @State private var selection: UUID?
    private let iconForApp: @MainActor (URL) -> NSImage

    init(controller: AppController, initialTab: Tab = .automatic,
         iconForApp: @escaping @MainActor (URL) -> NSImage = { NSWorkspace.shared.icon(forFile: $0.path) }) {
        self.controller = controller
        self.iconForApp = iconForApp
        _tab = State(initialValue: initialTab)
    }

    var body: some View {
        VStack(spacing: 10) {
            Picker("Settings", selection: $tab) {
                Text("Automatic").tag(Tab.automatic)
                Text("Manual").tag(Tab.manual)
                Text("About").tag(Tab.about)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 276)
            .onChange(of: tab) { _, _ in controller.cancelRecording() }

            if controller.shortcutsPaused {
                HStack {
                    Label("Shortcuts paused", systemImage: "pause.circle")
                    Spacer()
                    Button("Resume Shortcuts") { controller.toggleShortcutPause() }
                }
            }

            switch tab {
            case .automatic: automaticPane
            case .manual: manualPane
            case .about: AboutView(updates: controller.updates)
            }

            if tab != .about, let message = controller.notice {
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .help(message)
            }

            Divider()
            HStack {
                if tab != .about {
                    let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
                    Text(version.map { "QuickSwitch \($0)" } ?? "QuickSwitch")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button("Quit QuickSwitch") { NSApp.terminate(nil) }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .frame(width: 472)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var automaticPane: some View {
        VStack(spacing: 10) {
            GroupBox {
                VStack(spacing: 6) {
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
                    Divider()
                    Toggle(isOn: Binding(
                        get: { controller.showAppPreview }, set: { controller.setShowAppPreview($0) }
                    )) {
                        Text("Show app icon preview").frame(maxWidth: .infinity, alignment: .leading)
                    }
                    Divider()
                    Toggle(isOn: Binding(
                        get: { controller.cycleWindows }, set: { controller.setCycleWindows($0) }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Cycle through application windows")
                            Text("Applies to both Dock and manual shortcuts.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if controller.cycleWindows && controller.windowAccess != .granted {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(controller.windowAccess.needsHelp
                                 ? "Allow QuickSwitch in Accessibility. If it’s already on, quit and reopen QuickSwitch. If needed, remove it from the list and add it again from Applications."
                                 : "Allow QuickSwitch to bring windows to the front. You can still switch between apps without this permission.")
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Link("Open Accessibility Settings",
                                 destination: URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
                        }
                        .font(.callout)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    if controller.updates.isConfigured {
                        Divider()
                        HStack(spacing: 10) {
                            Text("Automatic updates")
                            Spacer()
                            UpdateButton(action: controller.updates)
                                .controlSize(.small)
                            Toggle("Automatic updates", isOn: Binding(
                                get: { controller.automaticallyUpdates },
                                set: { controller.setAutomaticUpdates($0) }
                            ))
                            .labelsHidden()
                        }
                    }
                }
                .toggleStyle(.switch)
                .padding(4)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Launch Dock apps with").font(.headline)
                    HStack(spacing: 6) {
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
                        Text("\(keys)1 opens the first pinned app after Finder and \(keys)2 opens the second. \(repeatHint)")
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(4)
            }
        }
    }

    private var repeatHint: String {
        guard controller.cycleWindows else { return "Press again to hide the active app." }
        switch controller.windowAccess {
        case .granted: return "Press again to cycle through windows or hide a single-window app."
        case .lost, .blocked: return "Press again to retry window cycling."
        case .missing, .denied: return "Until you allow Accessibility access, pressing again leaves the app visible."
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

    private var manualPane: some View {
        VStack(spacing: 8) {
            ScrollViewReader { proxy in
                List(selection: $selection) {
                    ForEach(controller.bindings) { app in
                        appRow(app).tag(app.id)
                    }
                }
                .frame(height: 192)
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
                let hint = controller.windowAccess == .granted
                    ? "Press again to cycle through windows."
                    : "Manual and Dock shortcuts work together."
                Text(controller.recordingID == nil ? hint : "Press a shortcut or Esc to cancel.")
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
        Image(nsImage: iconForApp(url))
            .resizable()
            .frame(width: 30, height: 30)
            .accessibilityHidden(true)
    }
}
