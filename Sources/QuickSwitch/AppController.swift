import AppKit
import ApplicationServices
import Carbon
import Combine
import ServiceManagement
import Sparkle
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class AppController: NSObject, NSApplicationDelegate, NSWindowDelegate, ObservableObject {
    @Published private(set) var modifiers: Modifiers = .option
    @Published private(set) var launchAtLogin = false
    @Published private(set) var showMenuBarIcon = true
    @Published private(set) var showAppPreview = true
    @Published private var shortcuts = ShortcutSession()
    var shortcutsPaused: Bool { shortcuts.paused }
    @Published private(set) var cycleWindows = WindowCyclingPreferences.defaultEnabled
    @Published private(set) var windowAccess = WindowAccess.missing
    @Published private(set) var dockApps: [URL] = []
    @Published private(set) var bindings: [AppBinding] = []
    @Published private(set) var recordingID: UUID?
    @Published private(set) var notice: String?
    @Published private(set) var automaticallyUpdates = true

    // Local builds without the release public key never contact the feed.
    private(set) lazy var updates = UpdateAction(
        isConfigured: Bundle.main.object(forInfoDictionaryKey: "SUPublicEDKey") != nil
    ) { [weak self] in self?.updateController?.checkForUpdates(nil) }
    private var updateController: SPUStandardUpdaterController?
    private var capturingSettings = false

    private let hotKeys = HotKeys()
    private let preview = SwitchPreview()
    private lazy var cyclingPreferences = WindowCyclingPreferences(defaults: .standard)
    private var windowCycler: WindowCycler?
    private var cycleRequests: [UUID: Task<Void, Never>] = [:]
    private var latestRequest = UUID()
    private var failed = Set<KeyChord>()
    private var dockUnavailable = false
    private var registrationNotice: String?
    private var actionNotice: String?
    private var statusItem: NSStatusItem?
    private weak var pauseItem: NSMenuItem?
    private var window: NSWindow?
    private lazy var aboutWindow = AboutWindow.make(updates: updates)
    private var monitor: Any?
    private var timer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let arguments = CommandLine.arguments
        if arguments.count == 3, arguments[1] == "--capture-settings" {
            capturingSettings = true
            windowAccess = .granted // Sample state only. Never query or prompt in capture mode.
            bindings = SettingsCapture.examples
            dockApps = bindings.dropFirst().map(\.url)
            SettingsCapture.run(controller: self, directory: URL(fileURLWithPath: arguments[2], isDirectory: true))
            return
        }

        let defaults = UserDefaults.standard
        defaults.register(defaults: ["showMenuBarIcon": true, "modifiers": Int(Modifiers.option.rawValue)])
        modifiers = Modifiers(rawValue: UInt32(truncatingIfNeeded: defaults.integer(forKey: "modifiers")))
            .intersection([.control, .option, .shift, .command])
        showMenuBarIcon = defaults.bool(forKey: "showMenuBarIcon")
        showAppPreview = preview.isEnabled
        cycleWindows = cyclingPreferences.enabled
        refreshWindowAccess()
        if let data = defaults.data(forKey: "bindings") {
            do {
                bindings = try JSONDecoder().decode([AppBinding].self, from: data)
            } catch {
                actionNotice = "Couldn’t read your manual shortcuts. Check your settings before making changes."
            }
        } else {
            bindings = [.finder]
        }
        hotKeys.onPress = { [weak self] key in self?.trigger(key) }
        if updates.isConfigured {
            let controller = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil,
                                                          userDriverDelegate: self)
            updateController = controller
            let updater = controller.updater
            updater.publisher(for: \.canCheckForUpdates).assign(to: &updates.$canCheck)
            updater.publisher(for: \.automaticallyChecksForUpdates)
                .combineLatest(updater.publisher(for: \.automaticallyDownloadsUpdates))
                .map { $0 && $1 }
                .assign(to: &$automaticallyUpdates)
        }
        updateMenu()
        updateLoginStatus()
        refresh(reset: true)

        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification,
                     NSWorkspace.sessionDidBecomeActiveNotification] {
            center.addObserver(self, selector: #selector(recover), name: name, object: nil)
        }
        for name in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification,
                     NSWorkspace.sessionDidResignActiveNotification] {
            center.addObserver(self, selector: #selector(suspendCycling), name: name, object: nil)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(recover),
            name: NSTextInputContext.keyboardSelectionDidChangeNotification, object: nil)

        let poll = Timer(timeInterval: 5, target: self, selector: #selector(tick), userInfo: nil, repeats: true)
        poll.tolerance = 1
        RunLoop.main.add(poll, forMode: .common)
        timer = poll

        let event = NSAppleEventManager.shared().currentAppleEvent
        let login = event?.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue
        if login != OSType(keyAELaunchedAsLogInItem) { showSettings() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !capturingSettings else { return false }
        showSettings()
        return true
    }

    func applicationWillTerminate(_ notification: Notification) {
        timer?.invalidate()
        resetWindowCycle()
        preview.dismiss()
        if let monitor { NSEvent.removeMonitor(monitor) }
        hotKeys.shutdown()
        NSWorkspace.shared.notificationCenter.removeObserver(self)
        NotificationCenter.default.removeObserver(self)
    }

    func applicationDidResignActive(_ notification: Notification) { cancelRecording() }
    func applicationDidBecomeActive(_ notification: Notification) {
        if !capturingSettings {
            updateLoginStatus()
            refreshWindowAccess()
        }
    }
    func windowWillMiniaturize(_ notification: Notification) { cancelRecording() }
    func windowDidResignKey(_ notification: Notification) { cancelRecording() }
    func windowWillClose(_ notification: Notification) { cancelRecording() }

    @objc private func showSettings() {
        updateLoginStatus()
        refreshWindowAccess()
        refresh()
        if window == nil {
            let view = NSHostingView(rootView: SettingsView(controller: self))
            let settings = NSWindow(contentRect: NSRect(origin: .zero, size: view.fittingSize),
                                    styleMask: [.titled, .closable, .miniaturizable],
                                    backing: .buffered, defer: false)
            settings.contentView = view
            settings.title = "QuickSwitch"
            settings.isReleasedWhenClosed = false
            settings.delegate = self
            settings.center()
            window = settings
        }
        NSApp.activate()
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
        window?.makeKeyAndOrderFront(nil)
        if cyclingPreferences.takeInitialPrompt(hasAccess: windowAccess.isTrusted) {
            requestWindowAccess()
        }
    }

    func setShowMenuBarIcon(_ visible: Bool) {
        showMenuBarIcon = visible
        UserDefaults.standard.set(visible, forKey: "showMenuBarIcon")
        updateMenu()
    }

    func setShowAppPreview(_ enabled: Bool) {
        preview.isEnabled = enabled
        showAppPreview = enabled
    }

    private var pauseTitle: String { shortcutsPaused ? "Resume Shortcuts" : "Pause Shortcuts" }

    @objc func toggleShortcutPause() {
        // Pause is session-only. Release the keys so other apps can use them.
        shortcuts.paused.toggle()
        pauseItem?.title = pauseTitle
        latestRequest = UUID()
        resetWindowCycle()
        preview.dismiss()
        actionNotice = nil
        cancelRecording()
        refresh(reset: true)
    }

    func setCycleWindows(_ enabled: Bool) {
        cycleWindows = enabled
        cyclingPreferences.enabled = enabled
        resetWindowCycle()
        actionNotice = nil
        if enabled {
            requestWindowAccess()
        } else {
            windowAccess = .missing
        }
        updateNotice()
    }

    private func requestWindowAccess() {
        let prompt = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        windowAccess = AXIsProcessTrustedWithOptions([prompt: true] as CFDictionary) ? .granted : .missing
    }

    private func refreshWindowAccess() {
        guard cycleWindows else { return }
        let access = windowAccess.refreshed(trusted: AXIsProcessTrusted())
        guard access != windowAccess else { return }
        windowAccess = access
        if !access.isTrusted { resetWindowCycle() }
        updateNotice()
    }

    private func resetWindowCycle() {
        for request in cycleRequests.values { request.cancel() }
        cycleRequests.removeAll()
        windowCycler = nil
    }

    @objc private func showAbout() {
        cancelRecording()
        aboutWindow.show()
    }

    private func updateMenu() {
        if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
        statusItem = nil
        guard showMenuBarIcon else { return }
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        let menu = NSMenu()
        let list = menu.addItem(withTitle: "Shortcuts", action: nil, keyEquivalent: "")
        let shortcutMenu = NSMenu(title: "Shortcuts")
        shortcutMenu.delegate = self
        list.submenu = shortcutMenu
        let pause = menu.addItem(withTitle: pauseTitle, action: #selector(toggleShortcutPause), keyEquivalent: "")
        pause.target = self
        pauseItem = pause
        menu.addItem(.separator())
        menu.addItem(withTitle: "About QuickSwitch", action: #selector(showAbout), keyEquivalent: "").target = self
        menu.addItem(withTitle: "QuickSwitch Settings…", action: #selector(showSettings), keyEquivalent: ",").target = self
        if let updateController {
            menu.addItem(withTitle: updates.title, action: #selector(SPUStandardUpdaterController.checkForUpdates(_:)),
                         keyEquivalent: "").target = updateController
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit QuickSwitch", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        item.menu = menu
        statusItem = item
        updateNotice()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        actionNotice = nil
        do {
            if enabled { try SMAppService.mainApp.register() }
            else { try SMAppService.mainApp.unregister() }
        } catch {
            actionNotice = "Couldn’t update login settings. \(error.localizedDescription)"
        }
        updateLoginStatus()
        if SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    }

    private func updateLoginStatus() {
        let status = SMAppService.mainApp.status
        launchAtLogin = status == .enabled || status == .requiresApproval
        updateNotice()
    }

    private func updateNotice() {
        let needsApproval = SMAppService.mainApp.status == .requiresApproval
        let loginMessage = needsApproval ? "Allow QuickSwitch in System Settings → General → Login Items." : nil
        let dockMessage = dockUnavailable && !modifiers.isEmpty
            ? "Can’t read the Dock order. Retrying automatically." : nil
        let accessMessage = windowAccess.needsHelp
            ? "Window cycling needs Accessibility access. Check QuickSwitch Settings → Automatic."
            : nil
        notice = actionNotice ?? accessMessage ?? registrationNotice ?? dockMessage ?? loginMessage
        if shortcutsPaused {
            statusItem?.button?.toolTip = "QuickSwitch shortcuts paused"
            statusItem?.button?.image = MenuBarIcon.paused
            return
        }
        statusItem?.button?.toolTip = notice ?? (updates.isReady ? "QuickSwitch update available" : "QuickSwitch")
        statusItem?.button?.image = notice == nil ? MenuBarIcon.normal : MenuBarIcon.warning
    }

    @objc private func tick(_ timer: Timer) {
        if window?.isVisible == true || windowAccess == .lost || windowAccess == .denied { refreshWindowAccess() }
        refresh()
    }

    @objc private func suspendCycling(_ notification: Notification) { resetWindowCycle() }

    @objc private func recover(_ notification: Notification) {
        if notification.name != NSTextInputContext.keyboardSelectionDidChangeNotification {
            resetWindowCycle()
            refreshWindowAccess()
        }
        refresh(reset: true)
    }

    private func refresh(reset: Bool = false) {
        let snapshot: [URL]? = modifiers.isEmpty ? [] : DockReader.read()
        let changed = snapshot.map { $0 != dockApps } ?? false
        let unavailable = snapshot == nil
        let availabilityChanged = unavailable != dockUnavailable
        dockUnavailable = unavailable
        if changed, let snapshot { dockApps = snapshot }
        if reset || changed || availabilityChanged || !failed.isEmpty {
            syncKeys(reset: reset)
        }
    }

    private func syncKeys(reset: Bool = false) {
        let plan = ShortcutPlan(dock: dockApps, modifiers: modifiers, manual: bindings)
        shortcuts.plan = plan
        guard recordingID == nil else { return }
        failed = hotKeys.sync(shortcuts.keysToRegister, reset: reset)
        let keys = failed.compactMap { plan.targets[$0]?.shortcut.display }.sorted().joined(separator: ", ")
        if !failed.isEmpty {
            registrationNotice = "Unavailable shortcuts (\(keys)). Quit Snap or change conflicting shortcuts. Retrying automatically."
        } else if !plan.overrides.isEmpty {
            registrationNotice = "Manual shortcuts take priority over Dock positions for \(plan.overrides.joined(separator: ", "))."
        } else {
            registrationNotice = nil
        }
        updateNotice()
    }

    func toggleModifier(_ modifier: Modifiers) {
        actionNotice = nil
        modifiers.formSymmetricDifference(modifier)
        UserDefaults.standard.set(Int(modifiers.rawValue), forKey: "modifiers")
        refresh()
        syncKeys()
    }

    private func trigger(_ key: KeyChord) {
        guard recordingID == nil else { return }
        // Read again on press so a new Dock order takes effect between polls.
        if ShortcutPlan.digits.contains(Int(key.code)) { refresh() }
        guard let target = shortcuts.target(for: key) else { return }
        performShortcut(target)
    }

    private func performShortcut(_ destination: ShortcutPlan.Target) {
        var target = destination
        let request = UUID()
        latestRequest = request
        actionNotice = nil
        let workspace = NSWorkspace.shared
        if !FileManager.default.fileExists(atPath: target.url.path),
           let id = target.bundleID, let relocated = workspace.urlForApplication(withBundleIdentifier: id) {
            target.url = relocated
        }
        let url = target.url
        guard url.isFileURL, url.pathExtension.lowercased() == "app" else { return }
        if let front = workspace.frontmostApplication {
            refreshWindowAccess()
            switch target.action(frontURL: front.bundleURL, frontBundleID: front.bundleIdentifier,
                                 canCycle: cycleWindows) {
            case .open: break
            case .hide:
                preview.dismiss()
                hide(front)
                return
            case .cycle:
                preview.dismiss()
                cycle(front, request: request)
                return
            }
        }
        resetWindowCycle()
        updateNotice()
        if FileManager.default.fileExists(atPath: url.path) {
            preview.show(for: url)
        } else {
            preview.dismiss()
        }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        let name = url.lastPathComponent
        workspace.openApplication(at: url, configuration: config) { [weak self] _, error in
            guard let error else { return }
            DispatchQueue.main.async { [weak self] in
                // A slow, failed launch must not dismiss a later app's preview.
                guard let self, self.latestRequest == request else { return }
                self.preview.dismiss()
                self.actionNotice = "Couldn’t open \(name). \(error.localizedDescription)"
                self.updateNotice()
            }
        }
    }

    private func cycle(_ app: NSRunningApplication, request: UUID) {
        let pid = app.processIdentifier
        if windowCycler?.pid != pid {
            resetWindowCycle()
            windowCycler = WindowCycler(pid: pid)
        }
        guard let cycler = windowCycler else { return }
        cycleRequests[request] = Task { [weak self, windowAccess] in
            defer { self?.cycleRequests[request] = nil }
            let isCurrent = { [weak self] in
                self?.windowCycler === cycler && self?.latestRequest == request &&
                    NSWorkspace.shared.frontmostApplication?.processIdentifier == pid
            }
            let result = await WindowCycleResult.perform(
                access: windowAccess, advance: { await cycler.advance() },
                isCurrent: isCurrent, isTrusted: { AXIsProcessTrusted() }
            )
            guard let self, isCurrent() else { return }
            switch result {
            case .hide, .raised:
                if self.windowAccess != .granted { self.windowAccess = .granted }
                if result == .hide {
                    self.hide(app)
                    return
                }
            case .accessDenied, .deniedRead:
                self.resetWindowCycle()
                self.windowAccess = AXIsProcessTrusted() ? .blocked : .denied
            case .unavailable, .interruptedRead:
                self.refreshWindowAccess()
                if !self.windowAccess.needsHelp {
                    let name = app.localizedName ?? "this app"
                    self.actionNotice = result == .interruptedRead
                        ? "Couldn’t read windows in \(name). Try again when the app is ready."
                        : "Couldn’t switch windows in \(name)."
                }
            case .inactive: break
            }
            self.updateNotice()
        }
    }

    private func hide(_ app: NSRunningApplication) {
        if !app.hide() { actionNotice = "Couldn’t hide \(app.localizedName ?? "this app")." }
        updateNotice()
    }
}

extension AppController: NSMenuDelegate {
    // Only the Shortcuts submenu uses this delegate. Refresh when it opens,
    // including Dock edits made since the last five-second poll.
    func menuNeedsUpdate(_ menu: NSMenu) {
        refresh()
        ShortcutMenu.populate(menu, plan: shortcuts.plan, failed: failed, paused: shortcutsPaused || recordingID != nil,
                              target: self, action: #selector(chooseShortcut(_:)))
    }

    @objc private func chooseShortcut(_ item: NSMenuItem) {
        // Use the destination the user saw, even if the Dock changed while the menu was open.
        guard !shortcutsPaused, recordingID == nil,
              let target = item.representedObject as? ShortcutPlan.Target else { return }
        performShortcut(target)
    }
}

extension AppController: SPUStandardUserDriverDelegate {
    func setAutomaticUpdates(_ enabled: Bool) {
        guard let updater = updateController?.updater else { return }
        updater.automaticallyChecksForUpdates = enabled
        updater.automaticallyDownloadsUpdates = enabled
    }

    // Sparkle presents its own alert. Keep a visible reminder for this Dock-less app.
    var supportsGentleScheduledUpdateReminders: Bool { true }

    func standardUserDriverWillHandleShowingUpdate(_ handleShowingUpdate: Bool, forUpdate update: SUAppcastItem,
                                                  state: SPUUserUpdateState) {
        updates.isReady = true
        updateMenu()
    }

    func standardUserDriverWillFinishUpdateSession() {
        guard updates.isReady else { return }
        updates.isReady = false
        updateMenu()
    }
}

extension AppController {
    func addApp() {
        cancelRecording()
        let picker = NSOpenPanel()
        picker.allowedContentTypes = [.applicationBundle]
        picker.directoryURL = URL(fileURLWithPath: "/Applications", isDirectory: true)
        picker.prompt = "Add"
        picker.canChooseDirectories = false
        picker.allowsMultipleSelection = false
        guard picker.runModal() == .OK, let url = picker.url else { return }
        guard !bindings.contains(where: { $0.url.standardizedFileURL.path == url.standardizedFileURL.path }) else {
            actionNotice = "That app is already on the Manual tab."
            updateNotice()
            return
        }
        let app = AppBinding(url: url)
        bindings.append(app)
        bindings.sort { $0.url.lastPathComponent.localizedStandardCompare($1.url.lastPathComponent) == .orderedAscending }
        saveBindings()
        record(app.id)
    }

    func removeApp(_ id: UUID) {
        cancelRecording()
        bindings.removeAll { $0.id == id }
        saveBindings()
    }

    func clearShortcut(_ id: UUID) {
        cancelRecording()
        guard let index = bindings.firstIndex(where: { $0.id == id }) else { return }
        bindings[index].shortcut = nil
        saveBindings()
    }

    private func saveBindings() {
        actionNotice = nil
        do {
            UserDefaults.standard.set(try JSONEncoder().encode(bindings), forKey: "bindings")
        } catch {
            actionNotice = "Couldn’t save manual shortcuts."
        }
        syncKeys()
    }

    func record(_ id: UUID) {
        cancelRecording()
        actionNotice = nil
        registrationNotice = nil
        updateNotice()
        recordingID = id
        hotKeys.sync([])
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            let consumed = MainActor.assumeIsolated {
                guard let self, self.recordingID == id else { return false }
                if !event.isARepeat { self.capture(event, for: id) }
                return true
            }
            return consumed ? nil : event
        }
        if monitor == nil {
            cancelRecording()
            actionNotice = "Couldn’t start the shortcut recorder."
            updateNotice()
        }
    }

    func cancelRecording() {
        guard recordingID != nil else { return }
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        recordingID = nil
        actionNotice = nil
        syncKeys()
    }

    private func capture(_ event: NSEvent, for id: UUID) {
        guard Int(event.keyCode) != kVK_Escape, let index = bindings.firstIndex(where: { $0.id == id }) else {
            cancelRecording()
            return
        }
        guard let shortcut = Shortcut(event: event) else {
            actionNotice = "Use a modifier with a key, or press Esc to cancel."
            updateNotice()
            return
        }
        if let other = bindings.first(where: { $0.id != id && $0.shortcut?.chord == shortcut.chord }) {
            actionNotice = "\(shortcut.display) already opens \(other.url.deletingPathExtension().lastPathComponent). Choose another shortcut."
            updateNotice()
            return
        }
        bindings[index].shortcut = shortcut
        cancelRecording()
        saveBindings()
    }
}
