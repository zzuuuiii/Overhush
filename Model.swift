import AppKit
import ServiceManagement

/// The choice in the window, the permissions and what runs in the background.
@MainActor
final class Model: NSObject, ObservableObject, NSOpenSavePanelDelegate {
    @Published var indicator: Indicator {
        didSet {
            guard indicator != oldValue else { return }
            defaults.set(indicator.rawValue, forKey: "indicator")
            apply()
        }
    }
    @Published var menuBarAllowed = false
    @Published var liveActivitiesAllowed = false
    @Published var opensAtLogin = false
    @Published var failed = false
    @Published var updatesAutomatically: Bool {
        didSet { defaults.set(updatesAutomatically, forKey: "updatesAutomatically") }
    }
    var isAllowed: Bool { menuBarAllowed && liveActivitiesAllowed }

    private let defaults = UserDefaults.standard
    private let queue = DispatchQueue(label: "overhush.apply", qos: .userInitiated)
    nonisolated(unsafe) private var watcher: Watcher? // only on `queue`
    private var target = ""

    override init() {
        indicator = defaults.string(forKey: "indicator").flatMap(Indicator.init) ?? .nothing
        updatesAutomatically = defaults.object(forKey: "updatesAutomatically") as? Bool ?? true
        super.init()
    }

    /// Changes follow one another, so a quick second click never overlaps the first one.
    func apply() {
        guard isAllowed else { return }
        let indicator = indicator
        queue.async { [self] in
            watcher?.stop()
            watcher = nil
            var ok = true
            switch indicator {
            case .nothing: break
            case .icon: ok = Preferences.restoreIcon()
            case .liveActivity:
                ok = Preferences.restoreIcon()
                ok = Preferences.restoreLiveActivities() && ok
            }
            if indicator != .liveActivity {
                watcher = Watcher(hidesIcon: indicator == .nothing) { ok in
                    DispatchQueue.main.async { self.report(ok) }
                }
                watcher?.start()
            }
            log.notice("Showing \(indicator.rawValue, privacy: .public): \(ok)")
            let result = ok
            DispatchQueue.main.async { self.report(result) }
        }
    }

    /// A refused change usually means that access was taken away in System Settings.
    private func report(_ ok: Bool) {
        if failed != !ok { failed = !ok }
        if !ok { refreshInBackground() }
    }

    func stop() {
        queue.sync {
            watcher?.stop()
            watcher = nil
        }
    }

    // MARK: Permissions

    /// macOS remembers a choice made in an Open panel and gives access to just that item, so Full
    /// Disk Access isn't needed. The bookmark is a backup.
    func restoreAccess() {
        for name in ["menuBarAccess", "liveActivitiesAccess"] {
            guard let data = defaults.data(forKey: name) else { continue }
            var isStale = false
            _ = (try? URL(resolvingBookmarkData: data, options: .withSecurityScope, bookmarkDataIsStale: &isStale))?
                .startAccessingSecurityScopedResource()
        }
        refresh()
    }

    func refresh() {
        menuBarAllowed = Preferences.canUseMenuBar
        liveActivitiesAllowed = Preferences.canUseLiveActivities
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    /// The checks start processes, so the window doesn't wait for them.
    func refreshInBackground() {
        opensAtLogin = SMAppService.mainApp.status == .enabled
        queue.async { [self] in
            let menuBar = Preferences.canUseMenuBar, liveActivities = Preferences.canUseLiveActivities
            DispatchQueue.main.async { [self] in
                let wasAllowed = isAllowed
                if menuBarAllowed != menuBar { menuBarAllowed = menuBar }
                if liveActivitiesAllowed != liveActivities { liveActivitiesAllowed = liveActivities }
                if isAllowed, !wasAllowed { apply() }
            }
        }
    }

    /// macOS wants both items chosen by hand. One click asks for whatever is missing, one after the other.
    func requestAccess() {
        NSApp.activate()
        if !menuBarAllowed {
            guard choose(Preferences.controlCenterFolder, name: "menuBarAccess", isFolder: true,
                         L("Klick auf „Erlauben“. Der richtige Ordner ist schon geöffnet.",
                           "Click Allow. The right folder is already open.")) else { return refresh() }
        }
        if !liveActivitiesAllowed {
            guard choose(Preferences.universalAccessFile, name: "liveActivitiesAccess", isFolder: false,
                         L("Klick auf „Erlauben“. Falls nichts markiert ist, wähle zuerst „com.apple.universalaccess.plist“.",
                           "Click Allow. If nothing is selected, choose “com.apple.universalaccess.plist” first."))
            else { return refresh() }
        }
        refresh()
        apply()
    }

    private func choose(_ url: URL, name: String, isFolder: Bool, _ message: String) -> Bool {
        target = url.standardizedFileURL.path
        let panel = NSOpenPanel()
        panel.delegate = self
        panel.canChooseFiles = !isFolder
        panel.canChooseDirectories = isFolder
        panel.showsHiddenFiles = true
        panel.directoryURL = url
        panel.message = message
        panel.prompt = L("Erlauben", "Allow")
        guard panel.runModal() == .OK, let chosen = panel.url, chosen.standardizedFileURL.path == target else { return false }
        if let data = try? chosen.bookmarkData(options: .withSecurityScope) { defaults.set(data, forKey: name) }
        _ = chosen.startAccessingSecurityScopedResource()
        return true
    }

    nonisolated func panel(_ sender: Any, shouldEnable url: URL) -> Bool {
        MainActor.assumeIsolated { url.standardizedFileURL.path == target }
    }

    // MARK: Login item

    /// On by default. Moving the app would leave the login item at the old place.
    func prepareLoginItem() {
        let path = Bundle.main.bundlePath
        let registered = defaults.string(forKey: "loginItemPath")
        guard registered != path else { return }
        if registered == nil || opensAtLogin {
            try? SMAppService.mainApp.unregister()
            setOpensAtLogin(true)
        }
        defaults.set(path, forKey: "loginItemPath")
    }

    func setOpensAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch { log.error("Login item: \(error)") }
        if on, SMAppService.mainApp.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}
