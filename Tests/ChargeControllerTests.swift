import Foundation
import Testing

/// The daemon's control loop against stand-ins for the battery, the wall-power switch and
/// macOS's charge limit, with its files in a temporary folder.
@Suite struct ChargeControllerTests {
    @Test func firstRunStartsFromTheMacOSLimit() {
        let rig = Rig(macOSLimit: .init(isEnabled: true, limit: 75))
        defer { rig.remove() }
        rig.start()
        #expect(rig.controller.status().settings.limit == 75)
        #expect(rig.store.load(ChargeSettings.self, from: .settings)?.limit == 75)
    }

    /// Each stretch off the charger is recorded, and with the smart limit on the helper works to its
    /// level: here 10 points used each time, plus the reserve, rounded up to the 50% floor.
    @Test func smartLimitLearnsFromStretchesOffTheCharger() {
        var settings = ChargeSettings.limit(80, sailing: 0)
        settings.smartLimit = true
        let rig = Rig(settings: settings)
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        var now = Date.now
        for _ in 0..<6 {
            rig.battery.pluggedIn = false
            rig.controller.tick(now: now)
            now += 3600
            rig.battery.percent = 60
            rig.battery.pluggedIn = true
            rig.controller.tick(now: now)
            now += 3600
            rig.battery.percent = 70
        }
        let smart = rig.controller.status().smartLimit
        #expect(smart?.sessions == 6)
        #expect(smart?.usual == 10)
        #expect(smart?.target == SmartLimit.lowest)
        #expect(rig.store.loadLines(UnplugSession.self, from: .sessions).count == 6)
        #expect(rig.controller.perform(.discharge) == nil)
        #expect(rig.controller.logEntries().contains { $0.message == "discharge to 50% started" })
    }

    @Test func smartLimitOffKeepsTheUsersLimit() {
        let rig = Rig(settings: .limit(80, sailing: 0))
        defer { rig.remove() }
        rig.battery.percent = 90
        rig.start()
        #expect(rig.controller.perform(.discharge) == nil)
        #expect(rig.controller.logEntries().contains { $0.message == "discharge to 80% started" })
    }

    /// A file damaged on every start would add a copy each time; only the newest three stay.
    @Test func startKeepsOnlyTheNewestUnreadableCopies() throws {
        let rig = Rig()
        defer { rig.remove() }
        let files = FileManager.default
        try files.createDirectory(at: rig.store.directory, withIntermediateDirectories: true)
        for second in 1...5 {
            try Data("{".utf8).write(to: rig.store.directory.appendingPathComponent("state.json.unreadable-\(second)"))
        }
        rig.start()
        let kept = try files.contentsOfDirectory(atPath: rig.store.directory.path).filter { $0.contains("unreadable") }
        #expect(kept.sorted() == ["state.json.unreadable-3", "state.json.unreadable-4", "state.json.unreadable-5"])
    }

    @Test func firstRunWithTheMacOSLimitOffStartsAt100() {
        let rig = Rig(macOSLimit: .init(isEnabled: false, limit: 80))
        defer { rig.remove() }
        rig.start()
        #expect(rig.controller.status().settings.limit == 100)
    }

    @Test func aLimitChosenInSystemSettingsBecomesTheLimit() {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 60
        rig.start()
        rig.macOSLimit.setting = .init(isEnabled: true, limit: 85)
        rig.controller.tick()
        #expect(rig.controller.status().settings.limit == 85)
        #expect(rig.store.load(ChargeSettings.self, from: .settings)?.limit == 85)
    }

    /// PowerUIAgent may refuse limits below 80%; the limit is then held by cutting wall power.
    @Test func aRefusedLowLimitIsHeldByCuttingWallPower() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.macOSLimit.lowest = 80
        rig.battery.percent = 60
        rig.start()
        #expect(rig.wallPower.connected == false)
        #expect(rig.controller.logEntries().contains { $0.message.contains("held by switching wall power") })
    }

    @Test func sleepReconnectsWallPower() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        #expect(rig.wallPower.connected == false)
        rig.controller.prepareForSleep()
        #expect(rig.wallPower.connected)
    }

    @Test func sleepKeepsWallPowerCutWhenDischargingAsleep() {
        var settings = ChargeSettings.limit(60, sailing: 5)
        settings.holdAsleep = true
        let rig = Rig(settings: settings)
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        rig.controller.prepareForSleep()
        #expect(rig.wallPower.connected == false)
    }

    @Test func stoppingTheHelperReconnectsWallPower() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        rig.controller.shutdown()
        #expect(rig.wallPower.connected)
    }

    /// Quitting Chargectl hands charging back to macOS: wall power on, the user's macOS limit back,
    /// and nothing changes until the app opens again, also after the helper restarts.
    @Test func quittingHandsChargingBackUntilTheAppOpens() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        #expect(rig.wallPower.connected == false)
        #expect(rig.controller.perform(.handBack) == nil)
        #expect(rig.wallPower.connected)
        #expect(rig.macOSLimit.setting == .default)
        #expect(rig.controller.status().activity == .off)
        rig.controller.tick()
        #expect(rig.wallPower.connected)
        let restarted = ChargeController(store: rig.store, smc: nil, battery: rig.battery, wallPower: rig.wallPower)
        restarted.finishStarting(macOSLimit: rig.macOSLimit)
        #expect(rig.wallPower.connected)
        #expect(restarted.perform(.resume) == nil)
        #expect(rig.wallPower.connected == false)
        #expect(rig.store.load(Bool.self, from: .handedBack) == nil)
    }

    @Test func resumeWithoutQuittingChangesNothing() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        let logged = rig.controller.logEntries().count
        #expect(rig.controller.perform(.resume) == nil)
        #expect(rig.controller.logEntries().count == logged)
        #expect(rig.wallPower.connected == false)
    }

    /// Without a reading nothing can be decided; the Mac must not keep running on its battery.
    @Test func wallPowerComesBackWhenTheBatteryCannotBeRead() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        #expect(rig.wallPower.connected == false)
        rig.battery.isReadable = false
        rig.controller.tick()
        rig.controller.tick()
        #expect(rig.wallPower.connected == false)
        rig.controller.tick()
        #expect(rig.wallPower.connected)
    }

    /// The log names the read's error, not a placeholder.
    @Test func aFailedBatteryReadLogsItsError() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.start()
        rig.battery.isReadable = false
        rig.controller.tick()
        #expect(rig.controller.logEntries().last?.message == "battery read failed: \(BatteryReadError.unreadable)")
    }

    /// Two failures at once would each look new on every tick and push everything else out of the log.
    @Test func failuresThatLastAreLoggedOnceEach() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 50
        rig.start()
        rig.battery.percent = 70
        rig.macOSLimit.isReadable = false
        rig.wallPower.isSwitchable = false
        for _ in 0..<5 { rig.controller.tick() }
        let messages = rig.controller.logEntries().map(\.message)
        #expect(messages.count(where: { $0.hasPrefix("reading the macOS charge limit failed") }) == 1)
        #expect(messages.count(where: { $0.hasPrefix("switching wall power failed") }) == 1)
    }

    @Test func anErrorGoesOnceItsCauseIsGone() {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.start()
        rig.battery.isReadable = false
        rig.controller.tick()
        #expect(rig.controller.status().lastError?.hasPrefix("battery read failed") == true)
        rig.battery.isReadable = true
        rig.controller.tick()
        #expect(rig.controller.status().lastError == nil)
    }

    /// The policy drops a job while charge control is off; Shortcuts must not say it started.
    @Test(arguments: [DaemonCommand.topUp, .discharge, .calibrate])
    func jobsAreRefusedWhileChargeControlIsOff(_ command: DaemonCommand) {
        var settings = ChargeSettings.limit(60, sailing: 5)
        settings.isEnabled = false
        let rig = Rig(settings: settings)
        defer { rig.remove() }
        rig.start()
        #expect(rig.controller.perform(command) != nil)
        #expect(rig.controller.status().mode == .automatic)
    }

    @Test func dischargeWaitsForTheFirstReading() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.isReadable = false
        rig.start()
        #expect(rig.controller.perform(.discharge) == "The battery has not been read yet. Try again.")
    }

    /// A switch that cannot be read may be cut: it is set anyway.
    @Test func wallPowerComesBackWhenNeitherTheBatteryNorTheSwitchCanBeRead() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        #expect(rig.wallPower.connected == false)
        rig.battery.isReadable = false
        rig.wallPower.isReadable = false
        for _ in 0..<3 { rig.controller.tick() }
        #expect(rig.wallPower.connected)
    }

    @Test func stoppingReconnectsWallPowerWhoseStateCannotBeRead() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        #expect(rig.wallPower.connected == false)
        rig.wallPower.isReadable = false
        rig.controller.shutdown()
        #expect(rig.wallPower.connected)
    }

    @Test func restoringForUninstallReconnectsWallPowerWhoseStateCannotBeRead() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        rig.wallPower.isReadable = false
        rig.controller.restoreForUninstall(macOSLimit: rig.macOSLimit)
        #expect(rig.wallPower.connected)
    }

    /// Uninstall runs a second copy of the helper with --restore, which never starts the control loop.
    @Test func restoringForUninstallGivesBackTheUsersMacOSLimit() {
        let rig = Rig(settings: .limit(90, sailing: 5))
        defer { rig.remove() }
        rig.start()
        #expect(rig.macOSLimit.setting.limit == 90)
        let second = ChargeController(store: rig.store, smc: nil, battery: rig.battery, wallPower: rig.wallPower)
        second.restoreForUninstall(macOSLimit: rig.macOSLimit)
        #expect(rig.macOSLimit.setting == .default)
    }

    /// Without the helper nothing would reconnect wall power, so it stays until that worked.
    @Test(arguments: [DaemonCommand.uninstall, .removeService])
    func theHelperStaysWhenWallPowerCannotBeReconnected(_ command: DaemonCommand) {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        #expect(rig.wallPower.connected == false)
        rig.wallPower.isSwitchable = false
        #expect(rig.controller.perform(command) == HelperInstall.stillCutMessage)
        #expect(rig.store.load(ChargeSettings.self, from: .settings)?.limit == 60)
        #expect(rig.controller.logEntries().contains { $0.message.hasPrefix("control service removed") } == false)
    }

    @Test func sleepReconnectsWallPowerWhoseStateCannotBeRead() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        rig.wallPower.isReadable = false
        rig.controller.prepareForSleep()
        #expect(rig.wallPower.connected)
    }

    @Test func aFailedReconnectIsReported() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.start()
        rig.wallPower.isSwitchable = false
        rig.controller.shutdown()
        #expect(rig.wallPower.connected == false)
        #expect(rig.controller.logEntries().contains { $0.message.hasPrefix("reconnecting wall power failed") })
    }

    /// An unanswered PowerUIAgent is logged; the tick goes on as if macOS had no limit.
    @Test func aFailedMacOSLimitReadIsLogged() {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 60
        rig.start()
        rig.macOSLimit.isReadable = false
        rig.controller.tick()
        #expect(rig.controller.logEntries().contains { $0.message.hasPrefix("reading the macOS charge limit failed") })
    }

    /// Settings that cannot be read are not a first run: macOS's limit must not replace them, and
    /// the file is kept aside instead of being overwritten.
    @Test func unreadableSettingsAreKeptAsideAndNotReplaced() throws {
        let rig = Rig(macOSLimit: .init(isEnabled: true, limit: 75))
        defer { rig.remove() }
        let files = FileManager.default
        try files.createDirectory(at: rig.store.directory, withIntermediateDirectories: true)
        let settingsFile = rig.store.directory.appendingPathComponent("settings.json")
        try Data("{\"limit\":".utf8).write(to: settingsFile)
        let controller = ChargeController(store: rig.store, smc: nil, battery: rig.battery, wallPower: rig.wallPower)
        controller.finishStarting(macOSLimit: rig.macOSLimit)
        #expect(controller.status().settings.limit != 75)
        let kept = try files.contentsOfDirectory(atPath: rig.store.directory.path).filter {
            $0.hasPrefix("settings.json.")
        }
        #expect(kept.count == 1)
        #expect(controller.logEntries().contains { $0.message.hasPrefix("settings could not be read") })
        let restarted = ChargeController(store: rig.store, smc: nil, battery: rig.battery, wallPower: rig.wallPower)
        restarted.finishStarting(macOSLimit: rig.macOSLimit)
        #expect(restarted.status().settings.limit != 75)
    }

    @Test func theStoreTellsAMissingFileFromAnUnreadableOne() throws {
        let rig = Rig()
        defer { rig.remove() }
        guard case .missing = rig.store.read(ChargeSettings.self, from: .settings) else {
            Issue.record("a missing file was not reported as missing")
            return
        }
        rig.store.save(ChargeSettings.limit(70, sailing: 5), to: .settings)
        #expect(rig.store.read(ChargeSettings.self, from: .settings).value?.limit == 70)
        try Data("[".utf8).write(to: rig.store.directory.appendingPathComponent("settings.json"))
        guard case .unreadable(_, let movedAside) = rig.store.read(ChargeSettings.self, from: .settings) else {
            Issue.record("a damaged file was not reported as unreadable")
            return
        }
        #expect(movedAside)
    }

    /// PowerUIAgent can be slow; each tick asks it for the limit once.
    @Test func macOSLimitIsReadOncePerTick() {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 60
        rig.start()
        rig.macOSLimit.reads = 0
        rig.controller.tick()
        #expect(rig.macOSLimit.reads == 1)
    }

    /// The XPC service answers from the board, without waiting for the main actor.
    @Test func theBoardFollowsEveryChange() {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 64
        rig.start()
        var changed = rig.controller.status().settings
        changed.limit = 70
        rig.controller.update(changed)
        #expect(rig.controller.board.status?.settings.limit == 70)
        #expect(rig.controller.board.history.last?.percent == 64)
        #expect(rig.controller.board.logs.last?.message == rig.controller.logEntries().last?.message)
    }

    /// Two clients change different settings from the same starting point: the second is told the
    /// settings changed instead of undoing the first.
    @Test func refusesAChangeMadeFromOlderSettings() {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.start()
        let before = rig.controller.status().settings
        var lower = before
        lower.limit = 70
        #expect(rig.controller.update(lower, ifUnchangedFrom: before) == .applied(lower))
        var off = before
        off.isEnabled = false
        #expect(rig.controller.update(off, ifUnchangedFrom: before) == .conflict(lower))
        #expect(rig.controller.status().settings == lower)
        #expect(rig.store.load(ChargeSettings.self, from: .settings) == lower)
    }

    /// Settings read over XPC have lost the fractions of a second in their dates; they still match.
    @Test func matchesSettingsAsTheyTravel() throws {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.start()
        var trip = rig.controller.status().settings
        trip.tripUntil = Date(timeIntervalSince1970: 1_800_000_000.25)
        rig.controller.update(trip)
        let seen = try Coding.decode(ChargeSettings.self, from: Coding.encode(rig.controller.status().settings))
        #expect(seen != trip)
        var lower = seen
        lower.limit = 70
        #expect(rig.controller.update(lower, ifUnchangedFrom: seen) == .applied(lower))
    }

    /// Without macOS's limit, charging during sleep would run past the limit.
    @Test func sleepKeepsALimitMacOSCannotHold() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 60
        rig.controller.finishStarting(macOSLimit: nil)
        rig.wallPower.connected = true
        rig.controller.prepareForSleep()
        #expect(rig.wallPower.connected == false)
    }

    @Test func sleepChargesALowBatteryAnyway() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 25
        rig.controller.finishStarting(macOSLimit: nil)
        #expect(rig.wallPower.connected)
        rig.controller.prepareForSleep()
        #expect(rig.wallPower.connected)
    }

    @Test func aSwitchThatDoesNothingIsReported() {
        let rig = Rig(settings: .limit(60, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 70
        rig.battery.current = 2
        rig.start()
        #expect(rig.wallPower.connected == false)
        for _ in 0..<ControlCheck.readings { rig.controller.tick() }
        #expect(rig.controller.status().controlProblem != nil)
    }

    @Test func aStoppedFullByDoesNotStartAgain() throws {
        var settings = ChargeSettings.limit(80, sailing: 5)
        settings.fullBy = try #require(
            FullBySchedule.once(hour: 0, minute: 0, after: .now, calendar: .current).map {
                var schedule = $0
                schedule.once = Date.now.addingTimeInterval(1800)
                return schedule
            })
        let rig = Rig(settings: settings)
        defer { rig.remove() }
        rig.battery.percent = 85
        rig.start()
        guard case .fullBy = rig.controller.status().mode else {
            Issue.record("Full by did not start")
            return
        }
        _ = rig.controller.perform(.stop)
        rig.controller.tick()
        #expect(rig.controller.status().mode == .automatic)
        #expect(rig.controller.status().skippedFullBy != nil)
    }

    /// The widgets and the Control page show the time after a skipped one.
    @Test func aSkippedFullByIsReported() throws {
        var settings = ChargeSettings.limit(80, sailing: 5)
        settings.fullBy = try #require(
            FullBySchedule.once(hour: 0, minute: 0, after: .now, calendar: .current).map {
                var schedule = $0
                schedule.once = Date.now.addingTimeInterval(6 * 3600)
                return schedule
            })
        let rig = Rig(settings: settings)
        defer { rig.remove() }
        rig.battery.percent = 80
        rig.start()
        #expect(rig.controller.status().skippedFullBy == nil)
        _ = rig.controller.perform(.skipFullBy)
        // The helper's copy of the settings went through JSON, which keeps whole seconds.
        let once = try #require(settings.fullBy?.once)
        let skipped = try #require(rig.controller.status().skippedFullBy)
        #expect(abs(skipped.timeIntervalSince(once)) < 1)
    }

    /// A line a crash cut short is skipped; the entry written after it is kept.
    @Test func anEntryAfterALineCutShortIsKept() throws {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.start()
        let file = rig.store.directory.appendingPathComponent("history.jsonl")
        let handle = try FileHandle(forWritingTo: file)
        try handle.seekToEnd()
        try handle.write(contentsOf: Data(#"{"date":"#.utf8))
        try handle.close()
        rig.controller.tick(now: Date.now.addingTimeInterval(61))
        #expect(rig.store.loadLines(HistorySample.self, from: .history).count == 2)
    }

    @Test func eachDayIsSummedUpOnce() throws {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        // Noon, not the clock: run within four minutes of midnight, the ticks below would fall on
        // the next day and sum up another one (the v0.3.9 release's first run did).
        let noon = try #require(Calendar.current.date(bySettingHour: 12, minute: 0, second: 0, of: .now))
        let today = Calendar.current.startOfDay(for: noon)
        let lateYesterday = HistorySample(
            date: today.addingTimeInterval(-60), percent: 92, temperature: 31, systemPower: 8, wallPower: 30,
            batteryPower: 0)
        rig.store.replaceLines([lateYesterday], in: .history)
        let controller = ChargeController(store: rig.store, smc: nil, battery: rig.battery, wallPower: rig.wallPower)
        controller.finishStarting(macOSLimit: rig.macOSLimit)
        controller.tick(now: noon.addingTimeInterval(120))
        controller.tick(now: noon.addingTimeInterval(240))
        #expect(controller.board.daily.map(\.minutesHighCharge) == [1])
        #expect(rig.store.loadLines(DailySample.self, from: .daily).count == 1)
    }

    @Test func turningChargeControlOffRestoresTheUsersMacOSLimit() {
        let rig = Rig(settings: .limit(80, sailing: 5), macOSLimit: .init(isEnabled: true, limit: 90))
        defer { rig.remove() }
        rig.battery.percent = 60
        rig.start()
        #expect(rig.macOSLimit.setting == .init(isEnabled: true, limit: 80))
        var off = rig.controller.status().settings
        off.isEnabled = false
        rig.controller.update(off)
        #expect(rig.macOSLimit.setting == .init(isEnabled: true, limit: 90))
        #expect(rig.store.load(MacOSChargeLimit.Setting.self, from: .macOSLimit) == nil)
    }

    @Test func historyAndLogsSurviveARestart() {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.battery.percent = 64
        rig.start()
        var changed = rig.controller.status().settings
        changed.limit = 70
        rig.controller.update(changed)

        let restarted = ChargeController(store: rig.store, smc: nil, battery: rig.battery, wallPower: rig.wallPower)
        #expect(restarted.historySamples().last?.percent == 64)
        #expect(restarted.logEntries().contains { $0.message == "settings: limit 80% → 70%" })
    }

    /// Recording appends a line; the files are rewritten only to drop old entries.
    @Test func historyIsAppendedOneLineAtATime() throws {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        rig.start()
        let file = rig.store.directory.appendingPathComponent("history.jsonl")
        let start = Date.now
        for minute in 1...5 {
            rig.controller.tick(now: start.addingTimeInterval(Double(minute) * 61))
        }
        let lines = try String(contentsOf: file, encoding: .utf8).split(separator: "\n")
        #expect(lines.count == 6)
        #expect(rig.controller.historySamples().count == 6)
    }

    @Test func historyFromOlderVersionsMovesToLines() {
        let rig = Rig(settings: .limit(80, sailing: 5))
        defer { rig.remove() }
        let old = (1...3).map { minute in
            HistorySample(
                date: .now.addingTimeInterval(Double(-minute) * 60 - 600), percent: 50 + minute, temperature: 30,
                systemPower: 8, wallPower: 30, batteryPower: 10)
        }
        rig.store.save(Array(old.reversed()), to: .history)
        let controller = ChargeController(store: rig.store, smc: nil, battery: rig.battery, wallPower: rig.wallPower)
        controller.finishStarting(macOSLimit: rig.macOSLimit)
        let files = FileManager.default
        #expect(files.fileExists(atPath: rig.store.directory.appendingPathComponent("history.json").path) == false)
        #expect(rig.store.loadLines(HistorySample.self, from: .history).prefix(3).map(\.percent) == [53, 52, 51])
        #expect(controller.historySamples().count == 4)
    }
}

/// A controller wired to fakes, with its files in a fresh temporary folder.
private struct Rig {
    let store: Store
    let battery = FakeBattery()
    let wallPower = FakeWallPower()
    let macOSLimit = FakeMacOSLimit()
    let controller: ChargeController

    init(settings: ChargeSettings? = nil, macOSLimit setting: MacOSChargeLimit.Setting = .default) {
        store = Store(
            directory: FileManager.default.temporaryDirectory.appendingPathComponent(
                "ChargeControllerTests-\(UUID().uuidString)", isDirectory: true))
        if let settings { store.save(settings, to: .settings) }
        macOSLimit.setting = setting
        controller = ChargeController(store: store, smc: nil, battery: battery, wallPower: wallPower)
    }

    func start() {
        controller.finishStarting(macOSLimit: macOSLimit)
    }

    func remove() {
        try? store.removeAll()
    }
}

extension MacOSChargeLimit.Setting {
    /// macOS's own default: on, at 80%.
    static let `default` = Self(isEnabled: true, limit: 80)
}

private final class FakeBattery: BatterySource {
    var percent = 70
    var pluggedIn = true
    var isReadable = true
    var current = 0.0

    func read(now: Date) throws -> BatterySnapshot {
        guard isReadable else { throw BatteryReadError.unreadable }
        return BatterySnapshot(
            date: now, percent: percent, isPluggedIn: pluggedIn, isCharging: current > 0, cycleCount: 100,
            designCycleCount: 1000, designCapacity: 5760, fullChargeCapacity: 5000, voltage: 12, current: current,
            temperature: 30, adapterWatts: pluggedIn ? 35 : nil, adapterName: nil, wallPower: pluggedIn ? 20 : 0,
            systemPower: 8, chargerVoltage: nil, chargerCurrent: nil, adapterVoltage: nil, minutesToFull: nil,
            minutesToEmpty: nil)
    }
}

private final class FakeWallPower: WallPowerSwitch {
    let key = "CHIE"
    var connected = true
    var isReadable = true
    var isSwitchable = true

    func isConnected() throws -> Bool {
        guard isReadable else { throw SMCError.keyUnavailable(key) }
        return connected
    }

    func set(connected: Bool) throws {
        guard isSwitchable else { throw SMCError.keyUnavailable(key) }
        self.connected = connected
    }
}

/// PowerUIAgent's charge limit. @unchecked: tests use it only from the main actor.
private nonisolated final class FakeMacOSLimit: MacOSLimitControl, @unchecked Sendable {
    var setting = MacOSChargeLimit.Setting(isEnabled: true, limit: 80)
    /// The lowest limit it accepts.
    var lowest = ChargeSettings.limitRange.lowerBound
    /// Calls to current().
    var reads = 0
    var isReadable = true

    func current() throws -> MacOSChargeLimit.Setting {
        reads += 1
        guard isReadable else { throw MacOSChargeLimit.LimitError.rejected("getMCLLimit", nil) }
        return setting
    }

    func isOptimizedChargingEnabled() -> Bool? { false }

    func apply(_ setting: MacOSChargeLimit.Setting) throws {
        if setting.isEnabled {
            try set(limit: setting.limit)
        } else {
            self.setting.isEnabled = false
        }
    }

    func set(limit: Int) throws {
        if limit >= 100 {
            setting.isEnabled = false
            return
        }
        guard limit >= lowest else {
            throw MacOSChargeLimit.LimitError.notApplied(requested: limit, actual: setting.limit)
        }
        setting = .init(isEnabled: true, limit: limit)
    }
}
