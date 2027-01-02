import AppKit
import CryptoKit
import Observation

/// Keeps Chargectl up to date from its GitHub releases. Checks shortly after launch, every hour
/// and when the Mac wakes; a release counts once its maintainers have signed it in the remote config.
/// With automatic updates on, or after Later in the dashboard's update prompt,
/// installs a new version once no Chargectl window is open. Skip This Version keeps one version from
/// being offered or installed until the person checks for updates themselves. The helper notices
/// the replaced app, restarts into its own new version and reopens the app.
@Observable
final class Updater {
    enum Phase: Equatable {
        case idle
        case checking
        case upToDate
        case available(String)
        /// The download, and how much of it is here in percent once GitHub has said how large it is.
        case downloading(String, Int?)
        /// A new version put away with Skip This Version.
        case skipped(String)
        case installing(String)
        case failed(String)
    }

    static let shared = Updater()
    private static let checkInterval: TimeInterval = 60 * 60
    /// A wake checks again unless the last check is this recent.
    private static let wakeRecheck: TimeInterval = 15 * 60
    /// How often a pending automatic install looks for a moment with no window open.
    private static let retryInterval = Duration.seconds(10 * 60)

    private(set) var phase = Phase.idle
    /// When GitHub last answered, kept across launches so Settings can say so after a restart.
    private(set) var lastChecked = UserDefaults.standard.object(forKey: PreferenceKey.lastUpdateCheck) as? Date
    @ObservationIgnored private var checkedSinceLaunch = false
    /// The version put off with Later in the update prompt. It installs once no Chargectl window is
    /// open. Kept in memory only, so the prompt shows again if Chargectl quits before that.
    private(set) var postponed: String?
    /// The version whose install failed, and why, for the update prompt to say so.
    private(set) var failure: (version: String, reason: String)?
    /// What the version on offer brings. nil when GitHub did not give its changelog.
    private(set) var notes: ReleaseNotes?
    @ObservationIgnored private var release: AppRelease?
    @ObservationIgnored private var download: URLSessionTask?
    /// The version Skip This Version put away. Scheduled checks don't offer it; Check for Updates
    /// does, and choosing Later or Restart to Update for it forgets the skip.
    private(set) var skipped = UserDefaults.standard.string(forKey: PreferenceKey.skippedUpdate)
    /// The version this one replaced and what this one brings, for What's New in the dashboard until
    /// it is put away.
    private(set) var updated: (from: String, notes: ReleaseNotes?)?
    /// Held while a check or an install runs, so scheduled, wake and manual ones never overlap. An
    /// install keeps it until the app quits into the new version.
    @ObservationIgnored private var lock: UpdateLock?
    @ObservationIgnored private var loop: Task<Void, Never>?
    @ObservationIgnored private var wake: Task<Void, Never>?

    static var isAutomatic: Bool {
        UserDefaults.standard.object(forKey: PreferenceKey.autoUpdate) as? Bool ?? true
    }

    /// The version the dashboard's update prompt offers: a new one, one installing, or one whose
    /// install just failed, unless it was put off with Later.
    var promptVersion: String? {
        let version: String? =
            switch phase {
            case .available(let version), .downloading(let version, _), .installing(let version): version
            case .failed: failure?.version
            default: nil
            }
        guard let version, version != postponed else { return nil }
        return version
    }

    var isBusy: Bool {
        switch phase {
        case .checking, .downloading, .installing: true
        default: false
        }
    }

    func start() {
        guard loop == nil else { return }
        loop = Task { [weak self] in
            try? await Task.sleep(for: .seconds(10))
            while !Task.isCancelled {
                await self?.runScheduled()
                try? await Task.sleep(for: Self.retryInterval)
            }
        }
        wake = Task { [weak self] in
            for await _ in NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification) {
                // The network takes a moment to come back after sleep.
                try? await Task.sleep(for: .seconds(30))
                guard !Task.isCancelled, let self else { return }
                if lastChecked.map({ Date.now.timeIntervalSince($0) >= Self.wakeRecheck }) ?? true {
                    await runScheduled(force: true)
                }
            }
        }
    }

    private func runScheduled(force: Bool = false) async {
        let due = lastChecked.map { Date.now.timeIntervalSince($0) >= Self.checkInterval } ?? true
        if force || due || !checkedSinceLaunch { await check() }
        // A skipped version that Check for Updates showed installs only when the person chooses it.
        guard Self.isAutomatic || postponed != nil, case .available(let version) = phase, version != skipped,
            !Dashboard.isShowingWindow
        else { return }
        await installAvailable()
    }

    /// Later in the update prompt: hides it for this version, which then installs once the
    /// dashboard is closed.
    func postpone() {
        guard let version = promptVersion else { return }
        postponed = version
        forgetSkip(of: version)
        Confirmations.shared.show(String(localized: "Updates when you close this window"))
    }

    /// Skip This Version in the update prompt: checks no longer offer this version on their own,
    /// and it doesn't install automatically. A newer version is offered as usual.
    func skip() {
        guard let version = promptVersion, !isBusy else { return }
        skipped = version
        UserDefaults.standard.set(version, forKey: PreferenceKey.skippedUpdate)
        release = nil
        failure = nil
        if postponed == version { postponed = nil }
        phase = .skipped(version)
    }

    private func forgetSkip(of version: String) {
        guard skipped == version else { return }
        skipped = nil
        UserDefaults.standard.removeObject(forKey: PreferenceKey.skippedUpdate)
    }

    /// Installs a version put off with Later, now that no Chargectl window is open.
    func installPostponed() async {
        guard postponed != nil, case .available = phase, !Dashboard.isShowingWindow else { return }
        await installAvailable()
    }

    /// Shows What's New the first time the dashboard opens on a newer version, after an update from
    /// here or from Homebrew.
    func announceNewVersion() {
        guard !Setup.isDemo else { return }
        let defaults = UserDefaults.standard
        let current = DaemonIdentity.version
        let last = defaults.string(forKey: PreferenceKey.lastDashboardVersion)
        defaults.set(current, forKey: PreferenceKey.lastDashboardVersion)
        if let last, AppRelease.isNewer(current, than: last) { updated = (last, Self.installedNotes) }
    }

    /// What this version brings, from the changelog inside the app.
    private static var installedNotes: ReleaseNotes? { notes(of: DaemonIdentity.version) }

    private static func notes(of version: String) -> ReleaseNotes? {
        Bundle.main.url(forResource: "CHANGELOG", withExtension: "md")
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
            .flatMap { ReleaseNotes(changelog: $0, version: version) }
    }

    /// Puts What's New away.
    func dismissUpdated() {
        updated = nil
    }

    /// Takes the update lock for a check or an install. nil, with nothing changed, while another one
    /// runs here or in another copy of Chargectl.
    private func takeLock() throws -> UpdateLock? {
        guard lock == nil else { return nil }
        let folder = try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        ).appendingPathComponent(DaemonIdentity.appIdentifier)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        lock = try UpdateLock.take(at: folder.appendingPathComponent("update.lock").path)
        return lock
    }

    /// manual: Check for Updates in Settings, which also offers a skipped version.
    func check(manual: Bool = false) async {
        guard !isBusy else { return }
        do {
            guard try takeLock() != nil else { return }
        } catch {
            phase = .failed(String(localized: "Could not check for updates: \(error.localizedDescription)"))
            return
        }
        defer { lock = nil }
        phase = .checking
        failure = nil
        // It changes without a release, so it is read on the same schedule; first, because it says
        // which release may be installed.
        await RemoteContent.shared.refresh()
        do {
            // Only where the redirect ends matters, so this asks for no page.
            var request = URLRequest(
                url: AppRelease.latest, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 30)
            request.httpMethod = "HEAD"
            let (_, response) = try await URLSession.shared.data(for: request)
            guard let response = response as? HTTPURLResponse, response.statusCode == 200,
                let page = response.url, let latest = AppRelease.parse(latest: page)
            else { throw UpdateError.noRelease }
            lastChecked = .now
            checkedSinceLaunch = true
            UserDefaults.standard.set(lastChecked, forKey: PreferenceKey.lastUpdateCheck)
            let offer = latest.offer(
                installed: DaemonIdentity.version, config: RemoteContent.shared.config, skipped: skipped,
                manual: manual)
            release = offer == .available ? latest : nil
            if offer != .available {
                notes = nil
            } else if notes?.version != latest.version {
                notes = await Self.notes(of: latest)
            }
            phase =
                switch offer {
                case .available: .available(latest.version)
                case .skipped: .skipped(latest.version)
                case .upToDate: .upToDate
                }
        } catch {
            phase = .failed(String(localized: "Could not check for updates: \(error.localizedDescription)"))
        }
    }

    /// What a release brings, from the changelog at its tag. An update works without it.
    nonisolated private static func notes(of release: AppRelease) async -> ReleaseNotes? {
        let request = URLRequest(url: release.changelog, timeoutInterval: 10)
        guard let (data, response) = try? await URLSession.shared.data(for: request),
            (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return ReleaseNotes(changelog: String(decoding: data, as: UTF8.self), version: release.version)
    }

    /// Stops the download. The version stays on offer.
    func cancelDownload() {
        download?.cancel()
    }

    func installAvailable() async {
        guard let release, !isBusy else { return }
        do {
            guard try takeLock() != nil else { return }
        } catch {
            failure = (release.version, error.localizedDescription)
            phase = .failed(String(localized: "The update to \(release.version) failed: \(error.localizedDescription)"))
            return
        }
        failure = nil
        forgetSkip(of: release.version)
        guard let app = Self.replaceableApp else {
            let reason = String(localized: "Chargectl updates itself only when it is in the Applications folder.")
            failure = (release.version, reason)
            phase = .failed(reason)
            lock = nil
            return
        }
        phase = .downloading(release.version, nil)
        do {
            guard let checksum = release.signedChecksum(in: RemoteContent.shared.config) else {
                throw UpdateError.unsigned
            }
            let zip = try await downloadArchive(of: release)
            defer { try? FileManager.default.removeItem(at: zip) }
            phase = .installing(release.version)
            try await Self.replace(app, with: zip, of: release, checksum: checksum)
        } catch let error as URLError where error.code == .cancelled {
            phase = .available(release.version)
            lock = nil
            return
        } catch {
            failure = (release.version, error.localizedDescription)
            phase = .failed(String(localized: "The update to \(release.version) failed: \(error.localizedDescription)"))
            lock = nil
            return
        }
        // The new copy starts right away; the helper then restarts into its own new version and
        // leaves an app started after the update alone. The lock goes when this process ends.
        Self.relaunch(app)
    }

    /// The running app, when it can replace itself: in Applications and writable by this user.
    private static var replaceableApp: URL? {
        let app = Bundle.main.bundleURL
        let files = FileManager.default
        guard app.path.hasPrefix("/Applications/"), files.isWritableFile(atPath: app.path),
            files.isWritableFile(atPath: app.deletingLastPathComponent().path)
        else { return nil }
        return app
    }

    /// Downloads the release's zip to a temporary file and keeps `phase` at how far it is.
    private func downloadArchive(of release: AppRelease) async throws -> URL {
        let progress = Task { [weak self] in
            while !Task.isCancelled {
                if let self, let download, download.countOfBytesExpectedToReceive > 0 {
                    let percent = Int(download.countOfBytesReceived * 100 / download.countOfBytesExpectedToReceive)
                    let now = Phase.downloading(release.version, min(percent, 100))
                    if phase != now { phase = now }
                }
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
        defer {
            progress.cancel()
            download = nil
        }
        let start = DownloadStart { [weak self] task in self?.download = task }
        let (file, response) = try await URLSession.shared.download(from: release.archive, delegate: start)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            try? FileManager.default.removeItem(at: file)
            throw UpdateError.download
        }
        return file
    }

    /// Checks a download against the release's signed SHA-256, its code signature, bundle identifier
    /// and version, then swaps it in for the installed app in one step.
    nonisolated private static func replace(
        _ app: URL, with zip: URL, of release: AppRelease, checksum: String
    ) async throws {
        let files = FileManager.default
        let staging = try files.url(
            for: .itemReplacementDirectory, in: .userDomainMask, appropriateFor: app, create: true)
        defer { try? files.removeItem(at: staging) }

        let actual = SHA256.hash(data: try Data(contentsOf: zip)).map { String(format: "%02x", $0) }.joined()
        guard actual == checksum.lowercased() else { throw UpdateError.checksum }

        try await run("/usr/bin/ditto", "-x", "-k", zip.path, staging.path)
        let new = staging.appendingPathComponent("Chargectl.app")
        try await run("/usr/bin/codesign", "--verify", "--deep", "--strict", new.path)
        // Releases signed with Chargectl's own certificate must be signed with that one.
        if let requirement = DaemonIdentity.requirement(identifier: DaemonIdentity.appIdentifier) {
            try await run("/usr/bin/codesign", "--verify", "--deep", "--strict", "-R=\(requirement)", new.path)
        }
        let info = NSDictionary(contentsOf: new.appendingPathComponent("Contents/Info.plist"))
        guard info?["CFBundleIdentifier"] as? String == DaemonIdentity.appIdentifier,
            info?["CFBundleShortVersionString"] as? String == release.version
        else { throw UpdateError.wrongApp }
        try? await run("/usr/bin/xattr", "-dr", "com.apple.quarantine", new.path)
        _ = try files.replaceItemAt(app, withItemAt: new)
    }

    /// Runs a tool and waits for it on ServiceInstaller's queue, so the wait never holds a thread
    /// of Swift's cooperative pool.
    nonisolated private static func run(_ tool: String, _ arguments: String...) async throws {
        let status = try await ServiceInstaller.runBlocking {
            Result { () throws -> Int32 in
                let process = Process()
                process.executableURL = URL(fileURLWithPath: tool)
                process.arguments = arguments
                process.standardOutput = FileHandle.nullDevice
                process.standardError = FileHandle.nullDevice
                try process.run()
                process.waitUntilExit()
                return process.terminationStatus
            }
        }.get()
        guard status == 0 else { throw UpdateError.tool((tool as NSString).lastPathComponent) }
    }

    private static func relaunch(_ app: URL) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.arguments = ["-c", "sleep 1; exec /usr/bin/open -g \"$0\"", app.path]
        try? process.run()
        exit(0)
    }
}

/// Hands over a download's task as soon as it starts, to follow it and to stop it.
private nonisolated final class DownloadStart: NSObject, URLSessionTaskDelegate {
    private let started: @MainActor @Sendable (URLSessionTask) -> Void

    init(_ started: @escaping @MainActor @Sendable (URLSessionTask) -> Void) {
        self.started = started
    }

    func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
        Task { @MainActor in started(task) }
    }
}

#if DEBUG
    extension Updater {
        /// The version after this one, for sample prompts.
        static var sampleVersion: String {
            var parts = DaemonIdentity.version.split(separator: ".").map { Int($0) ?? 0 }
            if parts.isEmpty { parts = [0] }
            parts[parts.count - 1] += 1
            return parts.map(String.init).joined(separator: ".")
        }

        /// Shows a phase without checking GitHub, for design renders and --update-available.
        func preview(_ phase: Phase, failure: (version: String, reason: String)? = nil) {
            self.phase = phase
            self.failure = failure
            notes = Self.sampleNotes
            postponed = nil
            updated = nil
        }

        /// Shows What's New as after an update, for design renders and --whats-new.
        func previewUpdated() {
            updated = ("0.5.0", Self.sampleNotes)
        }

        /// The last release's notes: what the next one brings is in changelog.d/ until then.
        private static var sampleNotes: ReleaseNotes? { installedNotes }
    }
#endif

enum UpdateError: LocalizedError {
    case noRelease
    case download
    case checksum
    case unsigned
    case wrongApp
    case tool(String)

    var errorDescription: String? {
        switch self {
        case .noRelease: String(localized: "GitHub did not point to a release.")
        case .download: String(localized: "The download failed.")
        case .checksum: String(localized: "The download did not match its signed checksum.")
        case .unsigned: String(localized: "Its maintainers have not signed this release for updates yet.")
        case .wrongApp: String(localized: "The download is not the expected Chargectl version.")
        case .tool(let name): String(localized: "\(name) failed.")
        }
    }
}
