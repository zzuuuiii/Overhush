import AppKit
import Security

/// Looks for a new version on GitHub once a day and installs it while the window is closed.
/// Only an app signed with the same certificate is accepted: a foreign file can't pass itself off as
/// an update, and macOS keeps the permissions.
@MainActor
final class Updater {
    private static let source = URL(string: "https://api.github.com/repos/zzuuuiii/Overhush/releases/latest")!
    private let app = Bundle.main.bundleURL
    private let defaults = UserDefaults.standard
    private var isBusy = false

    private enum Failure: Error { case response, image, signature }

    func start(when isAllowed: @escaping @MainActor () -> Bool) {
        let timer = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { _ = self?.check(isAllowed) }
        }
        timer.tolerance = 600
        RunLoop.main.add(timer, forMode: .common)
        DispatchQueue.main.asyncAfter(deadline: .now() + 60) { [weak self] in self?.check(isAllowed) }
    }

    /// For an app that quits right after launch: checks once if it is time to, then calls `done`.
    func checkOnce(when isAllowed: @escaping @MainActor () -> Bool, done: @escaping @MainActor () -> Void) {
        guard isDue(isAllowed) else { return done() }
        Task {
            // Right after login there may be no network yet.
            try? await Task.sleep(for: .seconds(60))
            await check(isAllowed)?.value
            done()
        }
    }

    private func isDue(_ isAllowed: @MainActor () -> Bool) -> Bool {
        guard !isBusy, isAllowed(), Self.certificate(app) != nil else { return false }
        guard let last = defaults.object(forKey: "lastUpdateCheck") as? Date else { return true }
        return Date().timeIntervalSince(last) >= 86_400
    }

    @discardableResult
    private func check(_ isAllowed: @escaping @MainActor () -> Bool) -> Task<Void, Never>? {
        guard isDue(isAllowed) else { return nil }
        isBusy = true
        return Task {
            defer { isBusy = false }
            do {
                if let folder = try await download() {
                    defer { try? FileManager.default.removeItem(at: folder) }
                    // The window may have been opened meanwhile: try again in an hour.
                    guard isAllowed() else { return }
                    try replace(with: folder.appendingPathComponent("Overhush.app"))
                    defaults.set(Date(), forKey: "lastUpdateCheck")
                    return restart()
                }
                defaults.set(Date(), forKey: "lastUpdateCheck")
            } catch {
                // Offline: try again in an hour, otherwise tomorrow.
                if !(error is URLError) { defaults.set(Date(), forKey: "lastUpdateCheck") }
                log.error("Update: \(error)")
            }
        }
    }

    /// A folder with the new, checked app, or nil if this is the latest version.
    private func download() async throws -> URL? {
        let (data, response) = try await Net.session.data(from: Self.source)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let tag = json["tag_name"] as? String,
              let image = (json["assets"] as? [[String: Any]])?
                  .compactMap({ ($0["browser_download_url"] as? String).flatMap(URL.init) })
                  .first(where: { $0.pathExtension == "dmg" }) else { throw Failure.response }
        let version = tag.trimmingCharacters(in: CharacterSet(charactersIn: "v"))
        let current = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        guard version.compare(current, options: .numeric) == .orderedDescending else { return nil }

        let files = FileManager.default
        let folder = files.temporaryDirectory.appendingPathComponent("Overhush-\(UUID().uuidString)")
        let mount = folder.appendingPathComponent("image"), new = folder.appendingPathComponent("Overhush.app")
        try files.createDirectory(at: mount, withIntermediateDirectories: true)
        do {
            let (file, _) = try await Net.session.download(from: image)
            let disk = folder.appendingPathComponent("Overhush.dmg")
            try files.moveItem(at: file, to: disk)
            guard await Self.run("/usr/bin/hdiutil", ["attach", "-nobrowse", "-readonly", "-noautoopen", "-mountpoint", mount.path, disk.path])
            else { throw Failure.image }
            let copied = await Self.run("/usr/bin/ditto", [mount.appendingPathComponent("Overhush.app").path, new.path])
            _ = await Self.run("/usr/bin/hdiutil", ["detach", mount.path, "-force"])
            guard copied else { throw Failure.image }
            guard Bundle(url: new)?.bundleIdentifier == Bundle.main.bundleIdentifier,
                  let own = Self.certificate(app), Self.certificate(new) == own else { throw Failure.signature }
            log.notice("Updating to \(version, privacy: .public)")
            return folder
        } catch {
            try? files.removeItem(at: folder)
            throw error
        }
    }

    /// The running app is moved aside, not overwritten, and comes back if the new one can't be copied.
    private func replace(with new: URL) throws {
        let files = FileManager.default
        let aside = try files.url(for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? files.removeItem(at: aside) }
        let old = aside.appendingPathComponent(app.lastPathComponent)
        try files.moveItem(at: app, to: old)
        do { try files.copyItem(at: new, to: app) } catch {
            try? files.removeItem(at: app)
            try? files.moveItem(at: old, to: app)
            throw error
        }
    }

    /// Opens the new version once this one has quit.
    private func restart() {
        let shell = Process()
        shell.executableURL = URL(fileURLWithPath: "/bin/sh")
        shell.arguments = ["-c", "for i in $(seq 100); do kill -0 \(getpid()) 2>/dev/null || break; sleep 0.1; done; /usr/bin/open -g \"$0\" --args --background", app.path]
        try? shell.run()
        NSApp.terminate(nil)
    }

    private nonisolated static func run(_ path: String, _ arguments: [String]) async -> Bool {
        await Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: path)
            process.arguments = arguments
            process.standardOutput = FileHandle.nullDevice
            process.standardError = FileHandle.nullDevice
            guard (try? process.run()) != nil else { return false }
            process.waitUntilExit()
            return process.terminationStatus == 0
        }.value
    }

    /// The certificate of a valid signature. nil for an ad hoc build, which therefore never updates itself.
    private static func certificate(_ url: URL) -> Data? {
        var code: SecStaticCode?
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, SecCSFlags(rawValue: kSecCSCheckAllArchitectures), nil) == errSecSuccess else { return nil }
        var info: CFDictionary?
        guard SecCodeCopySigningInformation(code, SecCSFlags(rawValue: kSecCSSigningInformation), &info) == errSecSuccess,
              let certificate = ((info as? [String: Any])?[kSecCodeInfoCertificates as String] as? [SecCertificate])?.first else { return nil }
        return SecCertificateCopyData(certificate) as Data
    }
}
