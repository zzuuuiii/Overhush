import Foundation
import notify
import os

let log = Logger(subsystem: "com.zzuuuiii.overhush", category: "indicator")

/// What macOS shows while an app uses System & App Protection Override.
enum Indicator: String, CaseIterable { case nothing, icon, liveActivity }

/// Keeps the Live Activity hidden and, for `.nothing`, the icon macOS shows in its place.
///
/// MenuBarAgent ignores the icon's entry while creating the icon and only obeys a change from allowed
/// to disallowed made after that. So the entry stays allowed while there is no icon ("armed") and is
/// disallowed as soon as the system log reports one, usually before it is drawn.
final class Watcher: NSObject, @unchecked Sendable {
    private enum Signal { case listChanged, drawn, removed }

    private let hidesIcon: Bool
    /// Everything about the icon runs on this queue, so its state needs no locks.
    private let queue = DispatchQueue(label: "overhush.icon", qos: .userInteractive)
    /// Everything about Live Activities, which starts processes and may take a moment.
    private let slowQueue = DispatchQueue(label: "overhush.liveActivities", qos: .utility)
    private var isRunning = false
    private var activity: NSObjectProtocol?

    private var stream: Process?
    private var buffer = Data()

    private var isArmed = false
    /// Bumped to call off whatever was scheduled before.
    private var step = 0
    private var scene: String?
    private var expectsItem = false
    private var menuBarPID: String?

    private var isFlipping = false
    private var flipEnded = Date.distantPast
    private var failures = 0
    private var sawIcon = false
    private var sawChange = false
    private var restartedMenuBar = false
    private var waiting: (signal: Signal, id: Int, then: (Bool) -> Void)?
    private var waitID = 0

    private let system = UserDefaults(suiteName: Preferences.universalAccess)
    private var known: Set<String> = []
    private var timer: DispatchSourceTimer?
    private var tapToken: Int32 = NOTIFY_TOKEN_INVALID

    /// Called with false when macOS refuses a change, and with true once one works again.
    private let onResult: @Sendable (Bool) -> Void

    init(hidesIcon: Bool, onResult: @escaping @Sendable (Bool) -> Void) {
        self.hidesIcon = hidesIcon
        self.onResult = onResult
    }

    func start() {
        queue.async { [self] in
            isRunning = true
            guard hidesIcon else {
                slowQueue.async { [self] in observeClients(); hideNewClients() }
                return
            }
            // Without this, macOS slows down an app without a window and the icon flashes.
            activity = ProcessInfo.processInfo.beginActivity(
                options: .userInitiatedAllowingIdleSystemSleep, reason: "Hiding the menu bar icon as it appears")
            Preferences.setIconVisibility(hidden: true)
            startStream()
        }
    }

    /// Returns once nothing writes anymore. Leaves the entry disallowed, never halfway.
    func stop() {
        queue.sync {
            isRunning = false
            step += 1
            waiting = nil
            stream?.terminate()
            if isArmed || isFlipping { Preferences.allowIcon(false) }
            isArmed = false
            if let activity { ProcessInfo.processInfo.endActivity(activity) }
        }
        slowQueue.sync {
            guard let timer else { return }
            timer.cancel()
            system?.removeObserver(self, forKeyPath: Preferences.stateKey)
            if tapToken != NOTIFY_TOKEN_INVALID { notify_cancel(tapToken) }
            self.timer = nil
        }
    }

    // MARK: Live Activities (on slowQueue)

    private func observeClients() {
        guard timer == nil, queue.sync(execute: { isRunning }) else { return }
        system?.addObserver(self, forKeyPath: Preferences.stateKey, options: [.new], context: nil)
        notify_register_dispatch("com.apple.coregraphics.eventTapAdded", &tapToken, slowQueue) { [weak self] _ in
            self?.hideNewClients()
        }
        let timer = DispatchSource.makeTimerSource(queue: slowQueue)
        timer.schedule(deadline: .now() + 20, repeating: 20, leeway: .seconds(5))
        timer.setEventHandler { [weak self] in self?.hideNewClients() }
        timer.resume()
        self.timer = timer
    }

    override func observeValue(forKeyPath: String?, of: Any?, change: [NSKeyValueChangeKey: Any]?, context: UnsafeMutableRawPointer?) {
        // macOS rewrites the state every few seconds. Only a different list of apps matters.
        let clients = Preferences.clients(in: change?[.newKey] as? Data)
        slowQueue.async { [self] in
            guard clients != known else { return }
            known = clients
            hideNewClients()
        }
    }

    private func hideNewClients() {
        guard queue.sync(execute: { isRunning }),
              let ids = Preferences.visibleClients()?.ids, !ids.isEmpty else { return }
        let saved = Preferences.setLiveActivities(hidden: true, for: ids)
        log.notice("Live Activity hidden for \(ids.joined(separator: ", "), privacy: .public): \(saved)")
        onResult(saved)
    }

    // MARK: System log

    private func startStream() {
        guard isRunning else { return }
        let process = Process(), pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        process.arguments = ["stream", "--style", "compact", "--level", "default", "--predicate", """
            (process == "MenuBarAgent" AND ((category == "SystemItemMenuBarPreferences" AND eventMessage CONTAINS "trackedApplications") \
            OR (category == "ProcessWorkspace" AND eventMessage CONTAINS "AXVisualSupportAgent" AND eventMessage CONTAINS "com.apple.appkit.status-items:") \
            OR (category == "scenes" AND eventMessage CONTAINS "clientDidConnectWith" AND eventMessage CONTAINS "AXVisualSupportAgent") \
            OR (category == "statusItems" AND eventMessage CONTAINS "Creating status item"))) \
            OR (process == "AXVisualSupportAgent" AND eventMessage CONTAINS "the menu extra")
            """]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        process.qualityOfService = .userInteractive
        buffer = Data()
        pipe.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil; return }
            self?.queue.async { self?.read(data) }
        }
        process.terminationHandler = { [weak self] _ in
            self?.queue.async {
                guard let self, self.isRunning else { return }
                // Nothing would report a new icon now, so it must not stay allowed.
                self.step += 1
                if self.isArmed { self.isArmed = false; Preferences.allowIcon(false) }
                self.queue.asyncAfter(deadline: .now() + 2) { self.startStream() }
            }
        }
        stream = process
        do { try process.run() } catch { log.error("log stream failed: \(error)") }
    }

    private func read(_ data: Data) {
        buffer.append(data)
        while let end = buffer.firstIndex(of: 0x0A) {
            let line = String(decoding: buffer[..<end], as: UTF8.self)
            buffer.removeSubrange(...end)
            handle(line)
        }
    }

    private func handle(_ line: String) {
        guard isRunning else { return }
        // The header repeats the predicate, so it only counts as "connected".
        if line.hasPrefix("Filtering the log data") { return connected() }
        if line.contains(" AXVisualSupportAgent[") {
            if line.contains("Removed the menu extra") {
                // Allowed too soon, the icon that is just going away would come back.
                arm(after: 0.4)
                // Often a Live Activity takes its place, because a new app is using the override.
                for delay in [0.8, 3] { slowQueue.asyncAfter(deadline: .now() + delay) { [self] in hideNewClients() } }
            } else if line.contains("Showing the menu extra") {
                disallow(after: 5)
            }
            return
        }
        guard line.contains(" MenuBarAgent[") else { return }
        if line.contains("trackedApplications") { return signal(.listChanged) }
        if line.contains("Creating status item") {
            guard expectsItem else { return }
            expectsItem = false
            return iconCreated()
        }
        if line.contains("clientDidConnectWith") {
            let pid = line.components(separatedBy: " MenuBarAgent[").dropFirst().first.map { String($0.prefix { $0 != ":" }) }
            if menuBarPID != nil, menuBarPID != pid { scene = nil }
            menuBarPID = pid
            return
        }
        guard let range = line.range(of: "com.apple.appkit.status-items:") else { return }
        if line.contains("Unregistering scene:") { return signal(.removed) }
        guard line.contains("Registered new scene:") else { return }
        if line.contains("Snapshot-") {
            // These scenes exist only for an icon that is drawn.
            sawIcon = true
            if isArmed { iconCreated() }
            return signal(.drawn)
        }
        let id = String(line[range.upperBound...].prefix(36))
        guard id != scene else { return }
        scene = id
        expectsItem = true
        disallow(after: 0.5)
    }

    // MARK: Menu bar icon (on queue)

    private func connected() {
        step += 1
        let current = step
        slowQueue.async { [self] in
            let clients = Preferences.visibleClients()
            queue.async { [self] in
                // Even if the icon has moved on meanwhile: nothing else starts this.
                slowQueue.asyncAfter(deadline: .now() + 1) { [self] in observeClients(); hideNewClients() }
                guard isRunning, step == current else { return }
                // macOS shows either the Live Activity or the icon. If an app isn't hidden yet, there is
                // no icon, and it can be caught the first time it appears.
                if let clients, !clients.ids.isEmpty || !clients.anyListed { arm(after: 0) } else { flip() }
            }
        }
    }

    private func arm(after delay: TimeInterval) {
        step += 1
        let current = step
        queue.asyncAfter(deadline: .now() + delay) { [self] in
            guard isRunning, step == current, !isArmed, !isFlipping else { return }
            isArmed = Preferences.allowIcon(true)
            if !isArmed { onResult(false) }
            log.notice("Ready for the next icon: \(self.isArmed)")
        }
    }

    /// In case the log line that reports the new icon never comes.
    private func disallow(after delay: TimeInterval) {
        step += 1
        let current = step
        queue.asyncAfter(deadline: .now() + delay) { [self] in
            guard isRunning, step == current, isArmed else { return }
            expectsItem = false
            iconCreated()
        }
    }

    private func iconCreated() {
        step += 1
        if isArmed {
            isArmed = false
            let saved = Preferences.allowIcon(false)
            log.notice("Caught the icon: \(saved)")
        } else if !isFlipping, Date() > flipEnded.addingTimeInterval(2) {
            failures = 0
            queue.asyncAfter(deadline: .now() + 1) { [self] in flip() }
        }
    }

    /// For an icon that is already there: allow it briefly, then disallow it, which macOS treats as
    /// the user removing it.
    private func flip() {
        guard isRunning, !isFlipping, !isArmed else { return }
        isFlipping = true
        sawIcon = false
        guard Preferences.allowIcon(true) else { isFlipping = false; return onResult(false) }
        // Right after login, MenuBarAgent can take several seconds to notice.
        wait(for: .listChanged, atMost: sawChange ? 10 : 3) { [self] noticed in
            if noticed { sawChange = true }
            // Disallowed before macOS draws it, the change would have no effect.
            if sawIcon { return finishFlip(noticed) }
            wait(for: .drawn, atMost: 0.7) { [self] _ in finishFlip(noticed) }
        }
    }

    private func finishFlip(_ noticed: Bool) {
        Preferences.allowIcon(false)
        wait(for: .removed, atMost: sawIcon ? 3 : 2) { [self] removed in
            isFlipping = false
            flipEnded = Date()
            log.notice("Icon removed: \(removed), was drawn: \(self.sawIcon)")
            if removed { failures = 0; return }
            // Noticed, but nothing drawn: there is no icon right now.
            if noticed, !sawIcon { failures = 0; return arm(after: 0) }
            failures += 1
            if failures == 2, !restartedMenuBar { return restartMenuBar() }
            guard failures < 6 else { return }
            queue.asyncAfter(deadline: .now() + 5 * pow(2, Double(failures))) { [self] in flip() }
        }
    }

    /// Last resort, once per launch: the menu bar then creates the icon anew, and that one is caught.
    private func restartMenuBar() {
        restartedMenuBar = true
        isArmed = Preferences.allowIcon(true)
        log.notice("Restarting the menu bar to remove a stuck icon")
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = ["MenuBarAgent"]
        try? process.run()
    }

    private func wait(for signal: Signal, atMost limit: TimeInterval, then: @escaping (Bool) -> Void) {
        waitID += 1
        let id = waitID
        waiting = (signal, id, then)
        queue.asyncAfter(deadline: .now() + limit) { [self] in
            guard isRunning, let waiting, waiting.id == id else { return }
            self.waiting = nil
            waiting.then(false)
        }
    }

    private func signal(_ signal: Signal) {
        guard let waiting, waiting.signal == signal else { return }
        self.waiting = nil
        waiting.then(true)
    }
}
