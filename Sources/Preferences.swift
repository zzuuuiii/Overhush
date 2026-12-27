import AppKit
import CoreGraphics
import notify

/// The two macOS settings that decide about the indicator: the list of apps whose Live Activity is
/// hidden, and Control Center's list of allowed menu bar icons. The originals are saved before the
/// first change. The approach follows Disbar (MIT, github.com/stuible/disbar).
enum Preferences {
    static let agent = "com.apple.accessibility.AXVisualSupportAgent"
    static let universalAccess = "com.apple.universalaccess"
    static let stateKey = "DisplayInUseState"
    private static let hiddenKey = "APIUsageLiveActivityHiddenClients"
    private static let iconKey = "NSStatusItem VisibleCC Item-0"
    private static let home = FileManager.default.homeDirectoryForCurrentUser
    static let controlCenterFolder = home.appendingPathComponent(
        "Library/Group Containers/group.com.apple.controlcenter/Library/Preferences", isDirectory: true)
    static let universalAccessFile = home.appendingPathComponent("Library/Preferences/com.apple.universalaccess.plist")
    private static var controlCenter: CFString {
        controlCenterFolder.appendingPathComponent("group.com.apple.controlcenter").path as CFString
    }
    private static let own = UserDefaults.standard

    @discardableResult
    private static func run(_ arguments: [String]) -> Data? {
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/defaults")
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return process.terminationStatus == 0 ? data : nil
    }

    // MARK: Access

    static var canUseMenuBar: Bool {
        (try? Data(contentsOf: controlCenterFolder.appendingPathComponent("group.com.apple.controlcenter.plist"))) != nil
    }

    /// Anyone can read this file, but macOS refuses writes without access. Only a try tells.
    static var canUseLiveActivities: Bool {
        guard run(["write", universalAccess, "OverhushProbe", "-bool", "true"]) != nil else { return false }
        run(["delete", universalAccess, "OverhushProbe"])
        return true
    }

    // MARK: Live Activity

    /// Read by a fresh process: this one also sees values macOS refused to save.
    /// nil means unreadable. Never write back then, or other apps' entries would be lost.
    private static func saved() -> (hidden: [String], state: Data?)? {
        guard let data = run(["export", universalAccess, "-"]),
              let domain = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [String: Any],
              let hidden = (domain[hiddenKey] ?? [String]()) as? [String] else { return nil }
        return (hidden, domain[stateKey] as? Data)
    }

    /// Apps macOS currently lists in the indicator.
    static func clients(in state: Data?) -> Set<String> {
        guard let state,
              let plist = try? PropertyListSerialization.propertyList(from: state, format: nil) as? [String: Any],
              let entries = plist["clients"] as? [[String: Any]] else { return [] }
        return Set(entries.compactMap { entry in
            guard let id = (entry["client"] as? [String: Any])?["identityKey"] as? String else { return nil }
            for prefix in ["bundle:", "path:"] where id.hasPrefix(prefix) { return String(id.dropFirst(prefix.count)) }
            return id
        })
    }

    /// Apps listening to keyboard and mouse. They show up here about ten seconds before macOS lists them.
    private static func tapOwners() -> Set<String> {
        var taps = [CGEventTapInformation](repeating: CGEventTapInformation(), count: 128)
        var count: UInt32 = 0
        guard CGGetEventTapList(128, &taps, &count) == .success else { return [] }
        return Set(taps.prefix(Int(count)).compactMap {
            guard $0.enabled, $0.options == .defaultTap,
                  let id = NSRunningApplication(processIdentifier: $0.tappingProcess)?.bundleIdentifier,
                  !id.hasPrefix("com.apple.") else { return nil }
            return id
        })
    }

    /// Apps whose Live Activity can still show, and whether any app is listed at all.
    static func visibleClients() -> (ids: [String], anyListed: Bool)? {
        guard let saved = saved() else { return nil }
        let listed = clients(in: saved.state)
        return (listed.union(tapOwners()).subtracting(saved.hidden).sorted(), !listed.isEmpty)
    }

    private typealias SetHidden = @convention(c) (CFString, Bool) -> Bool
    private static let setHidden: SetHidden? = {
        guard let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_LAZY),
              let symbol = dlsym(library, "_AXAPIUsageSetLiveActivityHiddenForClient") else { return nil }
        return unsafeBitCast(symbol, to: SetHidden.self)
    }()

    /// Returns true only once the change is on disk. macOS can refuse it and still report success.
    @discardableResult
    static func setLiveActivities(hidden: Bool, for ids: [String]) -> Bool {
        guard !ids.isEmpty else { return true }
        if let setHidden { for id in ids { _ = setHidden(id as CFString, hidden) } }
        func missing(_ list: [String]) -> [String] { ids.filter { list.contains($0) != hidden } }
        guard let after = saved()?.hidden else { return false }
        let rest = missing(after)
        if !rest.isEmpty {
            run(["write", universalAccess, hiddenKey, "-array"] + (hidden ? after + rest : after.filter { !rest.contains($0) }))
            notify_post("com.apple.accessibility.api-usage.live-activity-hidden-clients.changed")
            guard let final = saved()?.hidden, missing(final).isEmpty else { return false }
        }
        // Only apps Overhush hid itself: whatever was hidden before stays hidden when undoing.
        if hidden {
            own.set(Set(own.stringArray(forKey: "hiddenByOverhush") ?? []).union(ids).sorted(), forKey: "hiddenByOverhush")
        }
        return true
    }

    static func restoreLiveActivities() -> Bool {
        guard setLiveActivities(hidden: false, for: own.stringArray(forKey: "hiddenByOverhush") ?? []) else { return false }
        own.removeObject(forKey: "hiddenByOverhush")
        return true
    }

    // MARK: Menu bar icon

    private static func trackedApps() -> [Any]? {
        CFPreferencesSynchronize(controlCenter, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        guard let data = CFPreferencesCopyValue("trackedApplications" as CFString, controlCenter,
                                                kCFPreferencesCurrentUser, kCFPreferencesAnyHost) as? Data,
              let list = (try? PropertyListSerialization.propertyList(from: data, format: nil)) as? [Any],
              list.count.isMultiple(of: 2) else { return nil }
        return list
    }

    private static func index(in list: [Any]) -> Int? {
        stride(from: 0, to: list.count, by: 2).first {
            ((list[$0] as? [String: Any])?["bundle"] as? [String: Any])?["_0"] as? String == agent
        }
    }

    private static func save(_ list: [Any]) -> Bool {
        guard let data = try? PropertyListSerialization.data(fromPropertyList: list, format: .binary, options: 0)
        else { return false }
        CFPreferencesSetValue("trackedApplications" as CFString, data as CFData, controlCenter,
                              kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
        return CFPreferencesSynchronize(controlCenter, kCFPreferencesCurrentUser, kCFPreferencesAnyHost)
    }

    /// Keeps the entry as it was before Overhush touched it, for `restoreIcon`.
    private static func remember(_ list: [Any]) {
        guard own.object(forKey: "originalEntry") == nil else { return }
        own.set(index(in: list).map { [list[$0], list[$0 + 1]] } ?? [], forKey: "originalEntry")
    }

    /// Changes only this icon's entry, every other app's stays as it is.
    @discardableResult
    static func allowIcon(_ allowed: Bool) -> Bool {
        guard var list = trackedApps() else { return false }
        let i = index(in: list)
        remember(list)
        if let i {
            guard var value = list[i + 1] as? [String: Any] else { return false }
            if value["isAllowed"] as? Bool == allowed { return true }
            value["isAllowed"] = allowed
            list[i + 1] = value
        } else {
            let key = ["bundle": ["_0": agent]]
            list.insert(contentsOf: [key, ["isAllowed": allowed, "location": key, "menuItemLocations": [key]]], at: 0)
        }
        return save(list)
    }

    static func setIconVisibility(hidden: Bool) {
        // Already here: switching back right away must undo this too.
        if hidden, let list = trackedApps() { remember(list) }
        for host in [kCFPreferencesCurrentHost, kCFPreferencesAnyHost] {
            CFPreferencesSetValue(iconKey as CFString, hidden ? kCFBooleanFalse : nil, agent as CFString,
                                  kCFPreferencesCurrentUser, host)
            CFPreferencesSynchronize(agent as CFString, kCFPreferencesCurrentUser, host)
        }
    }

    static func restoreIcon() -> Bool {
        guard let original = own.array(forKey: "originalEntry") else { return true }
        setIconVisibility(hidden: false)
        guard var list = trackedApps() else { return false }
        if let i = index(in: list) { list.replaceSubrange(i..<(i + 2), with: original) }
        guard save(list) else { return false }
        own.removeObject(forKey: "originalEntry")
        return true
    }
}
