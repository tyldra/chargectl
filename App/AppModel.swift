import AppKit
import Observation
import ServiceManagement
import WidgetKit

enum ServiceState: Equatable {
    case checking
    case running
    case notInstalled
    /// Registered, waiting to be turned on in System Settings › Login Items.
    case needsApproval
    case notResponding(String)
}

struct Notice: Identifiable, Equatable {
    enum Action: Equatable {
        case installService
        case openLoginItems
        case openBatterySettings
    }

    var id: String { text }
    var text: String
    /// About the control service itself; pages that already explain it can skip these.
    var isService = false
    var action: Action?
    var actionTitle: String?
}

/// App-wide state: local battery readings plus the daemon's status, refreshed every few seconds.
@Observable
final class AppModel {
    /// Battery readings come from the SMC and refresh every second; the service is asked every
    /// third second.
    private static let refreshInterval = Duration.seconds(1)
    private static let serviceEvery = 3
    /// Seconds between looks at the calendar for trips.
    private static let calendarEvery = 15 * 60
    /// How long a helper may report another version while it restarts into an update.
    private static let helperStartGrace = HelperWait.restartGrace
    private static let conflictingApps = [
        "com.apphousekitchen.aldente-pro": "AlDente",
        "com.apphousekitchen.aldente": "AlDente",
    ]

    private(set) var battery: BatterySnapshot? {
        didSet { updateMenuBarItem() }
    }
    private(set) var batteryError: String?
    private(set) var status: DaemonStatus? {
        didSet { updateMenuBarItem() }
    }
    private(set) var service = ServiceState.checking {
        didSet { updateMenuBarItem() }
    }
    /// What the menu bar item shows. It changes far less often than the readings it comes from,
    /// and the item redraws only when it does.
    private(set) var menuBarItem = MenuBarItem()
    /// Which parts the menu bar item shows and in what order (Settings › Menu bar). Saved as it
    /// changes, except in a model built for rendering the design or the --demo build.
    var menuBarLayout = MenuBarLayout.standard {
        didSet {
            guard menuBarLayout != oldValue else { return }
            if !isPreview { UserDefaults.standard.set(menuBarLayout.stored, forKey: PreferenceKey.menuBarLayout) }
            updateMenuBarItem()
        }
    }
    /// The numbers in the menu bar item change at most every few seconds, by whole units.
    @ObservationIgnored private var wattsShown = SteadyValue(step: 1, interval: 10)
    @ObservationIgnored private var minutesShown = SteadyValue(step: 1, interval: 30)
    @ObservationIgnored private var degreesShown = SteadyValue(step: 1, interval: 30)
    private(set) var history: [HistorySample] = []
    private(set) var logs: [LogEntry] = []
    /// One point a day, for the long-term health chart.
    private(set) var daily: [DailySample] = []
    /// Plugged in, yet the battery runs down: the charger cannot run the Mac.
    private(set) var isChargerWeak = false
    /// The cells have stayed far apart at rest (CellBalance).
    private(set) var cellsDrifted = false
    @ObservationIgnored private var wideCellReadings = 0
    private(set) var macOSLimit: Int?
    private(set) var macOSDrains = false
    private(set) var conflictingApp: String?
    /// Battery current smoothed over about ten seconds, so time estimates do not jump.
    private(set) var smoothedCurrent: Double?
    /// When the helper was first seen reporting a version other than the app's.
    private var versionMismatchSince: Date?
    var message: String?

    @ObservationIgnored private let reader = BatteryReader(smc: try? SMC())
    @ObservationIgnored private let client = DaemonClient()
    @ObservationIgnored private let installer = ServiceInstaller()
    @ObservationIgnored private var refreshTask: Task<Void, Never>?
    @ObservationIgnored private var chargerCheck = ChargerCheck()
    @ObservationIgnored private var notifier: Notifier?
    @ObservationIgnored private var lastSnapshot: StatusSnapshot?
    /// What the widgets and controls showed last; they reload when it changes.
    @ObservationIgnored private var lastWidgetState: WidgetState?
    /// A model built for rendering the design: never reloads or sends anything.
    @ObservationIgnored private var isPreview = false

    init() {
        // Before UserLeftovers removes the percentage switch older versions saved.
        let defaults = UserDefaults.standard
        let stored = defaults.string(forKey: PreferenceKey.menuBarLayout)
        menuBarLayout = MenuBarLayout.load(
            stored: stored, legacyShowsPercentage: defaults.object(forKey: PreferenceKey.legacyShowPercentage) as? Bool)
        if stored == nil { defaults.set(menuBarLayout.stored, forKey: PreferenceKey.menuBarLayout) }
        notifier = Notifier()
        refreshTask = Task { [weak self] in
            var tick = 0
            while !Task.isCancelled {
                if tick % Self.serviceEvery == 0 {
                    await self?.refresh()
                } else {
                    self?.readBattery()
                }
                if tick % Self.calendarEvery == 5 { self?.checkCalendarTrips() }
                tick += 1
                try? await Task.sleep(for: Self.refreshInterval)
            }
        }
        UserLeftovers.removeInBackground()
        WidgetExtension.replaceStale()
        Updater.shared.start()
    }

    #if DEBUG
        /// Fixed state for rendering the design without a helper. Starts no tasks and talks to
        /// nothing.
        init(
            preview battery: BatterySnapshot?, status: DaemonStatus?, service: ServiceState, history: [HistorySample],
            logs: [LogEntry], macOSLimit: Int?, daily: [DailySample] = []
        ) {
            self.battery = battery
            self.status = status
            self.service = service
            self.history = history
            self.logs = logs
            self.daily = daily
            self.macOSLimit = macOSLimit
            smoothedCurrent = battery?.current
            isPreview = true
            updateMenuBarItem()
        }

        /// Changes the charger, Mac and battery readings every second, as a real Mac's do, so a
        /// debug build started with --demo --live-readings shows what live updates cost. Runs
        /// until the model goes away.
        func varyReadings() {
            Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(1))
                    guard let self, var battery = self.battery else { return }
                    let systemPower = Double.random(in: 7...14)
                    battery.date = .now
                    battery.systemPower = systemPower
                    battery.wallPower = systemPower
                    battery.chargerCurrent = systemPower / (battery.chargerVoltage ?? 20)
                    battery.temperature = Double.random(in: 28...31)
                    self.battery = battery
                }
            }
        }
    #endif

    var settings: ChargeSettings? { status?.settings }

    private func updateMenuBarItem() {
        let item = MenuBarItem(model: self, readings: menuBarReadings())
        if item != menuBarItem { menuBarItem = item }
    }

    /// The numbers for the parts that are on, held steady. A part that is off forgets its number,
    /// so turning it on shows the current one at once.
    private func menuBarReadings(at date: Date = .now) -> MenuBarReadings {
        let layout = menuBarLayout
        var readings = MenuBarReadings()
        if layout.isOn(.power) {
            readings.watts = wattsShown.update(menuBarWatts.map { Int($0.rounded()) }, at: date)
        } else {
            wattsShown = SteadyValue(step: wattsShown.step, interval: wattsShown.interval)
        }
        if layout.isOn(.time) {
            readings.minutes = minutesShown.update(estimate?.minutes, at: date)
        } else {
            minutesShown = SteadyValue(step: minutesShown.step, interval: minutesShown.interval)
        }
        if layout.isOn(.temperature) {
            let unit =
                UserDefaults.standard.string(forKey: PreferenceKey.temperatureUnit).flatMap(TemperatureUnit.init)
                ?? .systemDefault
            readings.degrees = degreesShown.update(
                battery?.temperature.map { Int(unit.value($0).rounded()) }, at: date)
        } else {
            degreesShown = SteadyValue(step: degreesShown.step, interval: degreesShown.interval)
        }
        return readings
    }

    /// W from the charger while plugged in; what the Mac draws on battery.
    var menuBarWatts: Double? {
        guard let battery else { return nil }
        if battery.isPluggedIn { return battery.wallPower.map { max($0, 0) } }
        return battery.systemPower ?? (battery.current < 0 ? -battery.batteryPower : nil)
    }
    var isControllable: Bool { service == .running && status?.adapterKey != nil }

    /// macOS's own charge limit is running the Mac on battery while Chargectl has the charger
    /// connected. Chargectl cannot override it; only turning that limit off can.
    var macOSIsDischarging: Bool {
        // Only without a helper: an installed helper sets macOS's limit itself, also while it starts.
        guard service == .notInstalled, macOSDrains, let macOSLimit, let battery, battery.isPluggedIn,
            battery.percent > macOSLimit,
            battery.current < -0.05
        else { return false }
        return status?.adapterEnabled ?? true
    }

    /// The daemon's view when it runs, otherwise what the registry says.
    var activitySummary: String {
        // With the service running, Chargectl sets macOS's limit itself.
        if service != .running, macOSIsDischarging, let macOSLimit {
            return String(localized: "macOS is discharging to its \(macOSLimit)% limit")
        }
        if let status { return status.activity.summary }
        guard let battery else { return String(localized: "reading the battery") }
        if !battery.isPluggedIn { return String(localized: "on battery") }
        return battery.isCharging ? String(localized: "charging") : String(localized: "plugged in, not charging")
    }

    var isDraining: Bool {
        if macOSIsDischarging { return true }
        if let status { return status.activity.isDraining }
        return battery.map { !$0.isPluggedIn } ?? false
    }

    var notices: [Notice] {
        var notices: [Notice] = []
        switch service {
        case .checking, .running:
            break
        case .notInstalled:
            notices.append(
                Notice(
                    text: ServiceInstaller.method == .launchdPlist
                        ? String(
                            localized: "Charge control needs its helper. Install it once; macOS asks for your password."
                        )
                        : String(
                            localized:
                                "Charge control needs its helper. Install it once, then turn it on in Login Items."),
                    isService: true, action: .installService, actionTitle: String(localized: "Install Helper")))
        case .needsApproval:
            notices.append(
                Notice(
                    text: String(
                        localized: "Turn on Chargectl in System Settings › Login Items to start charge control."),
                    isService: true, action: .openLoginItems, actionTitle: String(localized: "Open Login Items")))
        case .notResponding:
            notices.append(
                Notice(
                    text: String(localized: "The helper stopped. Install it again to restart charge control."),
                    isService: true,
                    action: .installService, actionTitle: String(localized: "Install Again")))
        }
        if service == .running, let helperVersion = status?.version, helperVersion != DaemonIdentity.version,
            let since = versionMismatchSince, Date.now.timeIntervalSince(since) > Self.helperStartGrace
        {
            notices.append(
                Notice(
                    text:
                        String(
                            localized:
                                "The helper is still version \(helperVersion). Install it again to update it to \(DaemonIdentity.version)."
                        ),
                    isService: true, action: .installService, actionTitle: String(localized: "Install Again")))
        }
        if service == .running, status?.adapterKey == nil {
            notices.append(
                Notice(text: String(localized: "This Mac exposes no wall-power key, so charging cannot be controlled."))
            )
        }
        if let conflictingApp {
            notices.append(
                Notice(text: String(localized: "\(conflictingApp) is also running. Quit it so the two don't fight.")))
        }
        if macOSIsDischarging, let macOSLimit {
            notices.append(
                Notice(
                    text:
                        String(
                            localized:
                                "macOS's own \(macOSLimit)% charge limit is running the Mac on battery. Turn it off in Battery settings so Chargectl can keep you on the charger."
                        ),
                    action: .openBatterySettings, actionTitle: String(localized: "Open Battery")))
        } else if service != .running, let macOSLimit, let settings, settings.isEnabled, settings.limit > macOSLimit {
            notices.append(
                Notice(
                    text: String(
                        localized: "macOS stops charging at \(macOSLimit)%. Turn its limit off in Battery settings.")))
        }
        if status?.optimizedChargingEnabled == true {
            notices.append(
                Notice(
                    text:
                        String(
                            localized:
                                "Optimized Battery Charging is on. It can hold or delay charging by itself; turn it off so Chargectl decides."
                        ),
                    action: .openBatterySettings, actionTitle: String(localized: "Open Battery")))
        }
        if let problem = status?.controlProblem { notices.append(Notice(text: HelperText.localized(problem))) }
        if isChargerWeak { notices.append(Notice(text: StatusEvent.weakCharger(battery?.adapterWatts).body)) }
        if cellsDrifted, let spread = CellBalance.spread(battery?.cellVoltages) {
            notices.append(
                Notice(
                    text:
                        String(
                            localized:
                                "The battery's cells are \(spread) mV apart at rest. Healthy cells stay within a few millivolts; a gap that stays this wide can mean a cell is wearing out. If it grows, have the battery checked."
                        )
                ))
        }
        if let error = status?.lastError { notices.append(Notice(text: HelperText.localized(error))) }
        if let message { notices.append(Notice(text: message)) }
        return notices
    }

    func readBattery() {
        do {
            battery = try reader.read()
            batteryError = nil
            if let current = battery?.current { smoothCurrent(current) }
            if let battery {
                chargerCheck.observe(
                    battery, wallPowerCut: status?.adapterEnabled == false, drainsOnPurpose: isDraining, now: .now)
                if chargerCheck.isWeak != isChargerWeak { isChargerWeak = chargerCheck.isWeak }
                wideCellReadings = CellBalance.wideReadings(
                    after: wideCellReadings, cells: battery.cellVoltages, current: battery.current)
                let drifted = wideCellReadings >= CellBalance.warningReadings
                if drifted != cellsDrifted { cellsDrifted = drifted }
            }
        } catch {
            batteryError = "\(error)"
        }
    }

    /// Follows a steady current slowly and a change of direction or a large step at once.
    private func smoothCurrent(_ current: Double) {
        guard let smoothed = smoothedCurrent, (smoothed > 0) == (current > 0), abs(current - smoothed) < 0.5
        else {
            smoothedCurrent = current
            return
        }
        smoothedCurrent = smoothed + (current - smoothed) * 0.15
    }

    /// Time until the charge reaches where Chargectl is taking it.
    var estimate: ChargeEstimate? {
        battery.map {
            ChargeEstimate.make(battery: $0, activity: status?.activity, current: smoothedCurrent ?? $0.current)
        }
    }

    func refresh() async {
        readBattery()
        let macOSPolicy = NativeChargeLimit.current()
        macOSLimit = macOSPolicy?.limit
        macOSDrains = macOSPolicy?.drains ?? false
        conflictingApp =
            Self.conflictingApps.first { id, _ in
                !NSRunningApplication.runningApplications(withBundleIdentifier: id).isEmpty
            }?.value
        do {
            status = try await client.status()
            // A new helper takes a few seconds to restart after an update; only a lasting
            // difference is shown.
            if status?.version == DaemonIdentity.version {
                versionMismatchSince = nil
            } else if versionMismatchSince == nil {
                versionMismatchSince = .now
            }
            if service != .running { message = nil }
            service = .running
            unreachableSince = nil
            if !didResumeHelper {
                didResumeHelper = true
                // A helper that Quit stopped waits for the app before it controls charging again.
                try? await client.perform(.resume)
                HelperHandBack.isPending = false
            }
        } catch {
            status = nil
            switch installer.registration {
            case .enabled:
                // The helper restarts after an install or an app update, and just after the Mac
                // starts, launchd can hold it back for a minute or more: give it time before
                // calling it unresponsive, more while launchd hasn't started it yet.
                let since = unreachableSince ?? .now
                unreachableSince = since
                helperJob = await ServiceInstaller.runBlocking { ServiceInstaller.helperJob() }
                service =
                    HelperWait.hasStopped(unreachableFor: Date.now.timeIntervalSince(since), job: helperJob)
                    ? .notResponding(error.localizedDescription) : .checking
            case .needsApproval:
                unreachableSince = nil
                service = .needsApproval
            case .notRegistered:
                unreachableSince = nil
                service = .notInstalled
            }
        }
        repairHelperIfNeeded()
        notifyChanges()
    }

    /// Posts what changed since the last refresh; nothing on the first one.
    private func notifyChanges() {
        guard let notifier else { return }
        var helperProblem: String?
        if case .notResponding = service {
            helperProblem =
                String(
                    localized:
                        "The helper stopped answering, so charging is not controlled. Open Chargectl to install it again."
                )
        }
        let snapshot = StatusSnapshot(
            activity: status?.activity, mode: status?.mode, helperProblem: helperProblem, weakCharger: isChargerWeak,
            adapterWatts: battery?.adapterWatts, controlProblem: status?.controlProblem != nil)
        if let lastSnapshot { notifier.post(StatusSnapshot.events(from: lastSnapshot, to: snapshot)) }
        lastSnapshot = snapshot
        reloadWidgetsIfNeeded()
    }

    private struct WidgetState: Equatable {
        /// Whether the helper answers, so the widgets refresh as soon as it is back.
        var helperAnswers: Bool
        var activity: ChargeActivity?
        var mode: ChargeMode?
        var settings: ChargeSettings?
        var isPluggedIn: Bool?
        /// The charge in 5% steps, so the ring follows without a reload every minute.
        var charge: Int?
    }

    /// Widgets refresh every five minutes by themselves; a change made here or by the helper shows
    /// at once.
    private func reloadWidgetsIfNeeded() {
        let state = WidgetState(
            helperAnswers: service == .running, activity: status?.activity, mode: status?.mode,
            settings: status?.settings,
            isPluggedIn: battery?.isPluggedIn, charge: battery.map { $0.percent / 5 })
        guard state != lastWidgetState else { return }
        let first = lastWidgetState == nil
        lastWidgetState = state
        guard !first else { return }
        WidgetCenter.shared.reloadAllTimelines()
        ControlCenter.shared.reloadAllControls()
    }

    /// Only helpers with the daily record are asked; an older one keeps its version until it is
    /// installed again.
    func loadDaily() async {
        if isPreview { return }
        guard let version = status?.version, DaemonIdentity.hasDailyHistory(version) else { return }
        if let samples = try? await client.daily() { daily = samples }
    }

    func loadHistory() async {
        if isPreview { return }
        // A helper that does not answer once, as while it restarts, keeps what the page shows.
        if let samples = try? await client.history() { history = samples }
    }

    func loadLogs() async {
        if isPreview { return }
        if let entries = try? await client.logs() { logs = entries }
    }

    /// Keeps the helper's trip time in step with the calendar while the smart limit uses it, and
    /// clears it otherwise.
    func checkCalendarTrips() {
        guard let settings = status?.settings, !isPreview else { return }
        let uses = settings.smartLimit && UserDefaults.standard.bool(forKey: PreferenceKey.calendarTrips)
        let trip = uses ? CalendarTrips.shared.nextTrip() : nil
        guard trip != settings.tripUntil else { return }
        update { $0.tripUntil = trip }
    }

    func update(_ change: @escaping (inout ChargeSettings) -> Void) {
        guard let helper = status else { return }
        var settings = helper.settings
        change(&settings)
        settings = settings.normalized()
        guard settings != helper.settings else { return }
        status?.settings = settings
        if isPreview {
            // No helper decides here, so follow the new settings the way it would.
            if let battery {
                status?.activity =
                    !settings.isEnabled
                    ? .off
                    : !battery.isPluggedIn
                        ? .onBattery
                        : battery.percent < settings.limit ? .charging(to: settings.limit) : .holding(settings.limit)
            }
            return
        }
        Task {
            do {
                // Made on the helper's own settings, so a change from Shortcuts or Control Center
                // since the last refresh stays.
                _ = try await client.change(change, from: helper)
                message = nil
            } catch DaemonClientError.timedOut {
                // The helper may still have taken the change: the status it reports decides.
                await refresh()
                message =
                    status?.settings == settings
                    ? nil
                    : String(localized: "The helper did not confirm the new settings in time. They may still apply.")
                return
            } catch {
                message = error.localizedDescription
            }
            await refresh()
        }
    }

    func perform(_ command: DaemonCommand) {
        if isPreview { return }
        Task {
            do {
                try await client.perform(command)
                message = nil
            } catch DaemonClientError.timedOut {
                // Not a failure: the command may have run. The refresh shows what the helper is doing.
                message = String(localized: "The helper did not answer in time. The command may still have run.")
            } catch {
                message = error.localizedDescription
            }
            await refresh()
        }
    }

    func handle(_ action: Notice.Action) {
        switch action {
        case .installService: installService()
        case .openLoginItems: ServiceInstaller.openLoginItems()
        case .openBatterySettings:
            NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")!)
        }
    }

    private(set) var isInstallingService = false
    @ObservationIgnored private var unreachableSince: Date?
    /// What launchd said about the helper's job the last time the helper didn't answer.
    @ObservationIgnored private var helperJob: LaunchdJob?
    @ObservationIgnored private var didRepairHelper = false
    /// Resume is sent once per launch, the first time the helper answers.
    @ObservationIgnored private var didResumeHelper = false
    @ObservationIgnored private var isStartingHelper = false
    @ObservationIgnored private var lastStartAttempt: Date?
    /// Shorter than the 20 seconds before the app calls the helper stopped, so a start that
    /// failed once, as when the app reopens right after Quit, is tried again before then.
    private static let startRetryInterval: TimeInterval = 8

    /// With SMAppService, an update or a stale registration can leave the helper registered but not
    /// running, or running an old build. Registering it again fixes that without a password, so it
    /// happens by itself, once per launch. A plist-installed helper restarts into updates itself.
    ///
    /// A plist-installed helper whose job is not loaded, which happens on the first start after a
    /// macOS update, is started again through HelperStartRule, without a password.
    private func repairHelperIfNeeded() {
        guard !isInstallingService, installer.registration == .enabled else { return }
        switch ServiceInstaller.method {
        case .launchdPlist:
            guard unreachableSince != nil, !isStartingHelper,
                lastStartAttempt.map({ Date.now.timeIntervalSince($0) > Self.startRetryInterval }) ?? true
            else { return }
            isStartingHelper = true
            lastStartAttempt = .now
            Task {
                let started = await ServiceInstaller.runBlocking { ServiceInstaller.startWithoutPassword() }
                isStartingHelper = false
                if started {
                    unreachableSince = .now
                    try? await Task.sleep(for: .seconds(2))
                    await refresh()
                }
            }
        case .appService:
            // After Quit stopped the helper there is nothing to wait for.
            let stopped =
                unreachableSince.map {
                    HelperHandBack.isPending
                        || HelperWait.hasStopped(unreachableFor: Date.now.timeIntervalSince($0), job: helperJob)
                }
                ?? false
            let outdated = versionMismatchSince.map { Date.now.timeIntervalSince($0) > Self.helperStartGrace } ?? false
            guard !didRepairHelper, stopped || outdated else { return }
            didRepairHelper = true
            installService()
        }
    }

    func installService() {
        if isPreview { return }
        guard !isInstallingService else { return }
        isInstallingService = true
        Task {
            do {
                try await installer.install()
                message = nil
            } catch ServiceInstallError.cancelled {
                message = nil
            } catch {
                message = String(localized: "The helper could not be installed: \(error.localizedDescription)")
            }
            isInstallingService = false
            // launchd needs a moment to start the service.
            try? await Task.sleep(for: .seconds(1))
            await refresh()
        }
    }

    /// The service removes itself (reconnecting wall power first); when it is not running, an
    /// administrator removes its launchd entry instead.
    func uninstallService() {
        Task {
            do {
                // The running helper reconnects wall power and restores the macOS limit first. When it
                // says it could not, it stays; when it does not answer, an administrator does both.
                if service == .running {
                    do {
                        try await client.perform(.removeService)
                    } catch DaemonClientError.rejected(let reason) {
                        throw ServiceInstallError.failed(reason)
                    } catch {}
                }
                try await installer.remove()
                message = nil
            } catch ServiceInstallError.cancelled {
                message = nil
            } catch {
                message = String(localized: "The helper could not be removed: \(error.localizedDescription)")
            }
            try? await Task.sleep(for: .seconds(1))
            await refresh()
        }
    }

    /// Removes everything Chargectl added: restores charging, deletes the daemon and its data,
    /// the Login Items entries, preferences, caches, saved state and crash reports, then deletes
    /// the app itself, and Homebrew's record of it when Homebrew installed it, and quits. Stops at the first step that fails, with a message.
    func uninstallEverything() async {
        // The running helper reconnects wall power, restores the macOS charge limit and removes its
        // own files. Whatever it could not remove, or a helper that is not running, is removed as
        // an administrator.
        if service == .running {
            try? await client.perform(.uninstall)
            for _ in 0..<20 where installer.leavesFiles { try? await Task.sleep(for: .milliseconds(250)) }
        }
        if installer.leavesFiles {
            do {
                try await installer.removeAll()
            } catch ServiceInstallError.cancelled {
                message = String(localized: "Uninstall stopped. The helper's files are still installed.")
                return
            } catch {
                message = String(localized: "Uninstall stopped: \(error.localizedDescription)")
                return
            }
        }
        ServiceInstaller.unregisterAll()
        // Development builds outside /Applications are left alone; only installed copies go. The app
        // goes first, so WidgetKit cannot start the widget extension again while its data is removed.
        let bundle = Bundle.main.bundleURL
        if bundle.path.hasPrefix("/Applications/") { try? FileManager.default.removeItem(at: bundle) }
        await Self.removeUserData()
        Self.reportLeftovers()
        Self.cleanUpAfterQuitting(brew: Self.homebrewInstall)
        exit(0)
    }

    /// Homebrew's `brew`, when Homebrew installed Chargectl as the `chargectl` cask or its tap is
    /// still added. Homebrew keeps its own record of the install, a cached download and the tap,
    /// and its next install or upgrade fails when the app it recorded is gone.
    private static var homebrewInstall: URL? {
        for prefix in ["/opt/homebrew", "/usr/local"] {
            let brew = URL(fileURLWithPath: "\(prefix)/bin/brew")
            let files = FileManager.default
            if files.isExecutableFile(atPath: brew.path),
                files.fileExists(atPath: "\(prefix)/Caskroom/chargectl")
                    || files.fileExists(atPath: "\(prefix)/Library/Taps/tyldra/homebrew-tools")
                    || files.fileExists(atPath: "\(prefix)/Library/Taps/tyldra-org/homebrew-tools")
            {
                return brew
            }
        }
        return nil
    }

    /// Starts UninstallCleanup.script, which outlives the app: once the app has quit it removes
    /// what quitting wrote again, the Dock tile and Homebrew's record. In a session of its own,
    /// or launchd would end it with the app.
    private static func cleanUpAfterQuitting(brew: URL?) {
        DetachedProcess.run([
            "/bin/sh", "-c", UninstallCleanup.script, "chargectl-cleanup", brew?.path ?? "",
            String(ProcessInfo.processInfo.processIdentifier),
        ])
    }

    /// Everything in UninstallCleanup.libraryItems, while the app is still on screen: macOS may ask
    /// to allow removing the widgets' data, which it protects as another app's.
    private static func removeUserData() async {
        let identifier = UninstallCleanup.bundleIdentifier
        let widgets = ["-U", String(getuid()), "-x", UninstallCleanup.widgetsProcess]
        await ServiceInstaller.runBlocking { run("/usr/bin/pkill", widgets) }
        UserDefaults.standard.removePersistentDomain(forName: identifier)
        CFPreferencesAppSynchronize(identifier as CFString)
        // Goes through cfprefsd, so its cached copy cannot write the file back after it is deleted.
        await ServiceInstaller.runBlocking { run("/usr/bin/defaults", ["delete", identifier]) }
        DarwinDirectories.removeEntries(withPrefix: identifier)
        let files = FileManager.default
        for item in UninstallCleanup.libraryItems { try? files.removeItem(at: library.appendingPathComponent(item)) }
        let reports = library.appendingPathComponent("Logs/DiagnosticReports")
        for name in (try? files.contentsOfDirectory(atPath: reports.path)) ?? []
        where UninstallCleanup.crashReportPrefixes.contains(where: name.hasPrefix) {
            try? files.removeItem(at: reports.appendingPathComponent(name))
        }
        let trash = files.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
        for name in (try? files.contentsOfDirectory(atPath: trash.path)) ?? []
        where name.hasPrefix("Chargectl") && name.hasSuffix(".app") {
            try? files.removeItem(at: trash.appendingPathComponent(name))
        }
    }

    /// The widgets' sandbox folders when they could not be removed, which happens when macOS
    /// protects them as another app's data, shown in Finder so they can be dragged to the Trash.
    /// The other items are not checked: this process may write some of them once more before it
    /// quits, and the script after quitting removes them again.
    private static func reportLeftovers() {
        let files = FileManager.default
        let left = UninstallCleanup.libraryItems.filter { $0.hasSuffix(UninstallCleanup.widgetsIdentifier) }
            .map { library.appendingPathComponent($0) }
            .filter { files.fileExists(atPath: $0.path) }
        guard !left.isEmpty else { return }
        let home = files.homeDirectoryForCurrentUser.path
        let alert = NSAlert()
        alert.messageText =
            String(
                localized:
                    "macOS kept Chargectl from removing \(left.count) folders")
        alert.informativeText =
            left.map { "~" + $0.path.dropFirst(home.count) }.joined(separator: "\n") + "\n\n"
            + String(localized: "Everything else is removed. Drag these to the Trash in Finder to finish.")
        alert.addButton(withTitle: String(localized: "Show in Finder"))
        alert.addButton(withTitle: String(localized: "Done"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn { NSWorkspace.shared.activateFileViewerSelecting(left) }
    }

    private static var library: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library")
    }

    /// Blocks until the tool exits; call it through ServiceInstaller.runBlocking.
    nonisolated private static func run(_ tool: String, _ arguments: [String]) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: tool)
        process.arguments = arguments
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
        } catch {
            // Waiting for a process that never started raises an exception.
            return
        }
        process.waitUntilExit()
    }
}
