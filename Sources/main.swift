import AppKit
import SwiftUI

/// Lives in the background without a Dock or menu bar icon. Opening the app shows the window.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let model = Model()
    private let updater = Updater()
    private var window: NSWindow?
    private var terminate: DispatchSourceSignal?

    func applicationDidFinishLaunching(_ notification: Notification) {
        signal(SIGTERM, SIG_IGN)
        terminate = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
        terminate?.setEventHandler { NSApp.terminate(nil) }
        terminate?.resume()

        NSApp.mainMenu = makeMenu()
        // Opened from the disk image or a random read-only place, permissions and login item wouldn't last.
        let path = Bundle.main.bundlePath
        if path.hasPrefix("/Volumes/") || path.contains("/AppTranslocation/") {
            let alert = NSAlert()
            alert.messageText = L("Leg Overhush zuerst in den Ordner „Programme“.", "Move Overhush to the Applications folder first.")
            alert.informativeText = L("Öffne es danach von dort.", "Then open it from there.")
            NSApp.activate()
            alert.runModal()
            return NSApp.terminate(nil)
        }
        Net.removeOldFiles()
        model.restoreAccess()
        model.prepareLoginItem()
        model.apply()
        let mayUpdate = { [weak self] in self?.window?.isVisible != true && self?.model.updatesAutomatically == true }
        guard launchedInBackground, model.isAllowed else {
            updater.start(when: mayUpdate)
            return showWindow()
        }
        guard model.indicator == .liveActivity else { return updater.start(when: mayUpdate) }
        // Nothing to do here, so the app quits. This launch is the only chance to look for an update.
        updater.checkOnce(when: mayUpdate) { [weak self] in
            guard let self else { return }
            if window?.isVisible == true || model.indicator != .liveActivity { return updater.start(when: mayUpdate) }
            NSApp.terminate(nil)
        }
    }

    func applicationWillTerminate(_ notification: Notification) { model.stop() }

    func applicationShouldHandleReopen(_ app: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    private var launchedInBackground: Bool {
        if CommandLine.arguments.contains("--background") { return true }
        guard let event = NSAppleEventManager.shared().currentAppleEvent else { return false }
        return event.eventID == AEEventID(kAEOpenApplication)
            && event.paramDescriptor(forKeyword: AEKeyword(keyAEPropData))?.enumCodeValue == OSType(keyAELaunchedAsLogInItem)
    }

    // MARK: Window

    private static let size = NSSize(width: 440, height: 519)
    private var contentHeight = size.height

    private func showWindow() {
        let window = window ?? makeWindow()
        self.window = window
        fitWindow()
        window.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: Self.size),
                              styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
                              backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.toolbar = NSToolbar(identifier: "OverhushSettings")
        window.toolbarStyle = .unifiedCompact
        window.titlebarSeparatorStyle = .none
        window.title = "Overhush"
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        let view = NSHostingView(rootView: SettingsView(model: model) { [weak self] height in
            self?.contentHeight = height
            self?.fitWindow()
        })
        view.sizingOptions = [] // fitWindow sets the height, both at once would keep growing the window
        window.contentView = view
        window.setContentSize(Self.size)
        window.center()
        window.delegate = self
        return window
    }

    /// The title bar stays where it is, the window grows or shrinks at the bottom.
    private func fitWindow() {
        guard let window, abs(window.frame.height - contentHeight) > 0.5 else { return }
        var frame = window.frame
        frame.origin.y += frame.height - contentHeight
        frame.size.height = contentHeight
        window.setFrame(frame, display: true)
    }

    /// Permissions and the login item can change in System Settings while the window is open.
    func windowDidBecomeKey(_ notification: Notification) {
        model.refreshInBackground()
    }

    /// Nothing left to do in the background: macOS shows the indicator by itself, or access is missing.
    func windowWillClose(_ notification: Notification) {
        if model.indicator == .liveActivity || !model.isAllowed { NSApp.terminate(nil) }
    }

    /// Not visible for an app without a Dock icon, but it makes ⌘W and ⌘Q work.
    private func makeMenu() -> NSMenu {
        let menu = NSMenu(), item = NSMenuItem(), submenu = NSMenu()
        for key in ["w", "q"] {
            submenu.addItem(withTitle: L("Schließen", "Close"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: key)
        }
        item.submenu = submenu
        menu.addItem(item)
        return menu
    }
}

MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    withExtendedLifetime(delegate) { app.run() }
}
