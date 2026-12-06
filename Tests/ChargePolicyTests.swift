import Foundation
import Testing

@Suite struct ChargePolicyTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    func decide(
        _ percent: Int, pluggedIn: Bool = true, temperature: Double? = 30,
        settings: ChargeSettings = .limit(55, sailing: 5), state: ControlState = ControlState()
    ) -> ChargeDecision {
        ChargePolicy.decide(
            PolicyInput(percent: percent, isPluggedIn: pluggedIn, temperature: temperature),
            settings: settings, state: state, now: now)
    }

    @Test func disabledControlReconnectsWallPowerAndClearsJobs() {
        var settings = ChargeSettings.limit(55, sailing: 5)
        settings.isEnabled = false
        let state = ControlState(mode: .topUp, adapterEnabled: false, heatPaused: true)
        let decision = decide(80, settings: settings, state: state)
        #expect(decision.state == ControlState())
        #expect(decision.activity == .off)
    }

    @Test func unpluggedAlwaysReconnects() {
        let decision = decide(80, pluggedIn: false, state: ControlState(adapterEnabled: false))
        #expect(decision.state.adapterEnabled)
        #expect(decision.activity == .onBattery)
    }

    @Test func aboveLimitCutsWallPower() {
        let decision = decide(80)
        #expect(decision.state.adapterEnabled == false)
        #expect(decision.activity == .aboveLimit(55))
        #expect(decision.activity.summary == "above the limit, discharging")
    }

    @Test func autoDischargeOffRunsOnTheCharger() {
        var settings = ChargeSettings.limit(55, sailing: 5)
        settings.autoDischarge = false
        let plugged = decide(80, settings: settings)
        #expect(plugged.state.holdLevel == 80)
        #expect(plugged.state.adapterEnabled)
        #expect(plugged.activity == .holdingAbove(80))
        #expect(plugged.activity.summary == "above the limit, running on the charger")
        #expect(plugged.activity.isDraining == false)
        let unplugged = decide(78, pluggedIn: false, settings: settings, state: plugged.state)
        #expect(unplugged.state.holdLevel == nil)
    }

    /// Without macOS's limit the charger would keep charging; cut power only above the plug-in level.
    @Test func autoDischargeOffStopsChargingPastThePlugInLevel() {
        var settings = ChargeSettings.limit(55, sailing: 5)
        settings.autoDischarge = false
        let plugged = decide(70, settings: settings)
        let charged = decide(71, settings: settings, state: plugged.state)
        #expect(charged.state.adapterEnabled == false)
        #expect(charged.state.holdLevel == 70)
        let back = decide(70, settings: settings, state: charged.state)
        #expect(back.state.adapterEnabled)
    }

    @Test func autoDischargeOffNeverRaisesTheHoldLevel() {
        var settings = ChargeSettings.limit(55, sailing: 5)
        settings.autoDischarge = false
        let plugged = decide(80, settings: settings)
        let lower = decide(76, settings: settings, state: plugged.state)
        #expect(lower.state.holdLevel == 76)
        #expect(decide(55, settings: settings, state: lower.state).state.holdLevel == nil)
    }

    /// Plugged in at 78% with an 80% limit, then the limit is lowered to 70%: hold at 78% on the
    /// charger instead of cutting wall power.
    @Test func loweringTheLimitWhilePluggedInHolds() {
        var settings = ChargeSettings.limit(80, sailing: 5)
        settings.autoDischarge = false
        let plugged = decide(78, settings: settings)
        #expect(plugged.state.holdLevel == nil)
        settings.limit = 70
        let lowered = decide(78, settings: settings, state: plugged.state)
        #expect(lowered.state.holdLevel == 78)
        #expect(lowered.state.adapterEnabled)
        #expect(lowered.activity == .holdingAbove(78))
    }

    @Test func turningAutoDischargeOffWhileDrainingHolds() {
        var settings = ChargeSettings.limit(55, sailing: 5)
        let draining = decide(80, settings: settings)
        #expect(draining.state.adapterEnabled == false)
        settings.autoDischarge = false
        let held = decide(79, settings: settings, state: draining.state)
        #expect(held.state.holdLevel == 79)
        #expect(held.state.adapterEnabled)
        #expect(held.activity == .holdingAbove(79))
    }

    /// State saved by an earlier version has no record of the settings; holding is the safe start.
    @Test func stateFromAnEarlierVersionHoldsAboveTheLimit() throws {
        var settings = ChargeSettings.limit(70, sailing: 5)
        settings.autoDischarge = false
        let json = #"{"wasPluggedIn":true,"overchargeCut":false,"adapterEnabled":false,"isSailing":true}"#
        let state = try JSONDecoder().decode(ControlState.self, from: Data(json.utf8))
        let decision = decide(78, settings: settings, state: state)
        #expect(decision.state.holdLevel == 78)
        #expect(decision.state.adapterEnabled)
    }

    @Test func holdLevelFromAnEarlierVersionIsKept() throws {
        let json = #"{"wasPluggedIn":true,"holdLevel":78,"isSailing":true}"#
        let state = try JSONDecoder().decode(ControlState.self, from: Data(json.utf8))
        #expect(state.phase == .holdingAbove(78))
    }

    @Test func phaseSurvivesSavingAndLoading() throws {
        for phase in [HoldPhase.charging, .sailing, .holdingAbove(83)] {
            let state = ControlState(phase: phase)
            #expect(try JSONDecoder().decode(ControlState.self, from: JSONEncoder().encode(state)).phase == phase)
        }
    }

    @Test func turningAutoDischargeOnDrainsToLimit() {
        var settings = ChargeSettings.limit(55, sailing: 5)
        settings.autoDischarge = false
        let held = decide(80, settings: settings)
        settings.autoDischarge = true
        let draining = decide(80, settings: settings, state: held.state)
        #expect(draining.state.holdLevel == nil)
        #expect(draining.activity == .aboveLimit(55))
    }

    @Test func reachingLimitStartsSailing() {
        let decision = decide(55)
        #expect(decision.state.adapterEnabled == false)
        #expect(decision.activity == .sailing(limit: 55, lowerBound: 50))
    }

    @Test func insideBandKeepsDirection() {
        var charging = ControlState(adapterEnabled: true)
        charging.wasPluggedIn = true
        var sailing = ControlState(adapterEnabled: false)
        sailing.wasPluggedIn = true
        #expect(decide(52, state: charging).state.adapterEnabled)
        #expect(decide(52, state: sailing).state.adapterEnabled == false)
    }

    /// Plugging in inside the sailing range starts sailing instead of a short top-up to the limit.
    @Test func plugInInsideTheBandSails() {
        let unplugged = decide(52, pluggedIn: false, settings: .limit(55, sailing: 5))
        let pluggedIn = decide(52, settings: .limit(55, sailing: 5), state: unplugged.state)
        #expect(pluggedIn.state.adapterEnabled == false)
        #expect(pluggedIn.activity == .sailing(limit: 55, lowerBound: 50))
    }

    @Test func plugInAtTheLowerBoundCharges() {
        let unplugged = decide(50, pluggedIn: false, settings: .limit(55, sailing: 5))
        let pluggedIn = decide(50, settings: .limit(55, sailing: 5), state: unplugged.state)
        #expect(pluggedIn.state.adapterEnabled)
        #expect(pluggedIn.activity == .charging(to: 55))
    }

    @Test func lowerBoundReconnects() {
        let decision = decide(50, state: ControlState(adapterEnabled: false))
        #expect(decision.state.adapterEnabled)
        #expect(decision.activity == .charging(to: 55))
    }

    @Test func noSailingHoldsAtLimit() {
        let settings = ChargeSettings.limit(80, sailing: 0)
        #expect(decide(80, settings: settings).activity.summary == "holding at 80%")
        #expect(decide(79, settings: settings, state: ControlState(adapterEnabled: false)).state.adapterEnabled)
    }

    @Test func fullLimitNeverCutsWallPower() {
        let settings = ChargeSettings.limit(100, sailing: 5)
        #expect(decide(100, settings: settings).state.adapterEnabled)
        #expect(decide(100, settings: settings).activity == .full)
    }

    @Test func heatPausesUntilCooledBelowHysteresis() {
        var settings = ChargeSettings.limit(80, sailing: 5)
        settings.heatProtection = true
        settings.heatThreshold = 35
        let hot = decide(60, temperature: 35, settings: settings)
        #expect(hot.activity == .heatPaused)
        #expect(hot.state.adapterEnabled == false)
        let cooling = decide(60, temperature: 33.5, settings: settings, state: hot.state)
        #expect(cooling.activity == .heatPaused)
        let cool = decide(60, temperature: 32.9, settings: settings, state: cooling.state)
        #expect(cool.state.adapterEnabled)
        #expect(cool.activity == .charging(to: 80))
    }

    @Test func topUpIgnoresLimitThenFinishes() {
        let topping = decide(80, state: ControlState(mode: .topUp))
        #expect(topping.state.adapterEnabled)
        #expect(topping.activity == .toppingUp)
        let done = decide(100, state: topping.state)
        #expect(done.state.mode == .automatic)
        #expect(done.event == "top up finished at 100%")
        #expect(done.state.adapterEnabled == false)
    }

    @Test func dischargeRunsOnBatteryToTarget() {
        let draining = decide(70, state: ControlState(mode: .discharge(to: 55)))
        #expect(draining.state.adapterEnabled == false)
        #expect(draining.activity == .discharging(to: 55))
        let done = decide(55, state: draining.state)
        #expect(done.state.mode == .automatic)
    }

    @Test func calibrationWalksThroughPhases() {
        let start = ControlState(mode: .calibrate(.draining, since: now))
        let draining = decide(40, state: start)
        #expect(draining.state.adapterEnabled == false)
        let charging = decide(15, state: draining.state)
        #expect(charging.state.mode == .calibrate(.charging, since: now))
        #expect(charging.state.adapterEnabled)
        let holding = decide(100, state: charging.state)
        #expect(holding.state.mode == .calibrate(.holding, since: now))
        #expect(holding.state.adapterEnabled)
        let finished = ChargePolicy.decide(
            PolicyInput(percent: 100, isPluggedIn: true, temperature: 30), settings: .limit(55, sailing: 5),
            state: holding.state, now: now.addingTimeInterval(ChargePolicy.calibrationHold))
        #expect(finished.state.mode == .automatic)
        #expect(finished.activity == .aboveLimit(55))
    }

    func native(_ percent: Int, settings: ChargeSettings, state: ControlState = ControlState()) -> ChargeDecision {
        ChargePolicy.decide(
            PolicyInput(percent: percent, isPluggedIn: true, temperature: 30, canSetMacOSLimit: true),
            settings: settings, state: state, now: now)
    }

    /// The reported case: limit 72%, at 90%, automatic discharge off.
    @Test func autoDischargeOffHoldsOnTheChargerThroughMacOS() {
        var settings = ChargeSettings.limit(72, sailing: 5)
        settings.autoDischarge = false
        let first = native(90, settings: settings)
        #expect(first.state.adapterEnabled)
        #expect(first.macOSLimit == 90)
        #expect(first.activity == .holdingAbove(90))
        let drifted = native(88, settings: settings, state: first.state)
        #expect(drifted.macOSLimit == 88)
        #expect(drifted.state.adapterEnabled)
        let below80 = native(79, settings: settings, state: drifted.state)
        #expect(below80.macOSLimit == 80)
        #expect(below80.state.adapterEnabled)
        let charged = native(80, settings: settings, state: below80.state)
        #expect(charged.state.adapterEnabled)
        #expect(charged.macOSLimit == 80)
    }

    @Test func limitAt80OrMoreIsEnforcedByMacOS() {
        let settings = ChargeSettings.limit(85, sailing: 5)
        let below = native(60, settings: settings)
        #expect(below.state.adapterEnabled)
        #expect(below.macOSLimit == 85)
        #expect(below.activity == .charging(to: 85))
        let at = native(85, settings: settings)
        #expect(at.state.adapterEnabled)
        #expect(at.activity == .holding(85))
        #expect(at.activity.isDraining == false)
        let above = native(90, settings: settings)
        #expect(above.state.adapterEnabled)
        #expect(above.activity == .aboveLimit(85))
    }

    @Test func limitBelow80CutsWallPowerWithMacOSAsBackstop() {
        let settings = ChargeSettings.limit(60, sailing: 5)
        let above = native(70, settings: settings)
        #expect(above.state.adapterEnabled == false)
        #expect(above.macOSLimit == 80)
    }

    @Test func topUpLiftsTheMacOSLimit() {
        let decision = native(70, settings: .limit(85, sailing: 5), state: ControlState(mode: .topUp))
        #expect(decision.macOSLimit == 100)
        #expect(decision.state.adapterEnabled)
    }

    func below80(_ percent: Int, settings: ChargeSettings, state: ControlState = ControlState()) -> ChargeDecision {
        ChargePolicy.decide(
            PolicyInput(
                percent: percent, isPluggedIn: true, temperature: 30, canSetMacOSLimit: true, macOSLimitFloor: 20),
            settings: settings, state: state, now: now)
    }

    /// Limit 75%: discharge from 90% with wall power cut, then hold at 75% on the charger
    /// through a macOS limit of 75%.
    @Test func limitBelow80IsHeldByMacOSOnTheCharger() {
        let settings = ChargeSettings.limit(75, sailing: 5)
        let draining = below80(90, settings: settings)
        #expect(draining.state.adapterEnabled == false)
        #expect(draining.macOSLimit == nil)
        #expect(draining.activity == .aboveLimit(75))
        let arrived = below80(75, settings: settings, state: draining.state)
        #expect(arrived.state.adapterEnabled)
        #expect(arrived.macOSLimit == 75)
        #expect(arrived.activity == .holding(75))
        #expect(arrived.activity.isDraining == false)
    }

    @Test func sailingHoldsTheDriftedChargeUntilTheLowerBound() {
        let settings = ChargeSettings.limit(75, sailing: 5)
        let atLimit = below80(75, settings: settings)
        #expect(atLimit.state.isSailing)
        let drifted = below80(73, settings: settings, state: atLimit.state)
        #expect(drifted.state.adapterEnabled)
        #expect(drifted.macOSLimit == 73)
        #expect(drifted.activity == .sailingHold(73, resumeAt: 70))
        let resume = below80(70, settings: settings, state: drifted.state)
        #expect(resume.state.isSailing == false)
        #expect(resume.macOSLimit == 75)
        #expect(resume.activity == .charging(to: 75))
    }

    /// The reported case: limit 55%, sailing 7%, plugged in at 52%. macOS holds the charge where
    /// it is instead of charging to 55%, until it drifts to 48%.
    @Test func plugInInsideTheBandHoldsThroughMacOS() {
        var settings = ChargeSettings.limit(55, sailing: 7)
        settings.autoDischarge = false
        let unplugged = ChargePolicy.decide(
            PolicyInput(percent: 52, isPluggedIn: false, temperature: 30, canSetMacOSLimit: true, macOSLimitFloor: 20),
            settings: settings, state: ControlState(), now: now)
        let pluggedIn = below80(52, settings: settings, state: unplugged.state)
        #expect(pluggedIn.state.isSailing)
        #expect(pluggedIn.state.adapterEnabled)
        #expect(pluggedIn.macOSLimit == 52)
        #expect(pluggedIn.activity == .sailingHold(52, resumeAt: 48))
        let atLowerBound = below80(48, settings: settings, state: pluggedIn.state)
        #expect(atLowerBound.activity == .charging(to: 55))
    }

    /// After a reported case: limit 70%, sailing 8%, plugged in inside the band (63% here). macOS
    /// had already started charging and kept going after its limit was lowered to 63%. The sailing
    /// level stays at 63% instead of following that charge up; a charge well past it cuts wall power.
    @Test func sailingNeverRaisesTheLevelWhileCharging() {
        let settings = ChargeSettings.limit(70, sailing: 8)
        let pluggedIn = plugged(63, charging: true, settings: settings, state: ControlState())
        #expect(pluggedIn.macOSLimit == 63)
        #expect(pluggedIn.activity == .sailingHold(63, resumeAt: 62))
        let finishing = plugged(65, charging: true, settings: settings, state: pluggedIn.state)
        #expect(finishing.macOSLimit == 63)
        #expect(finishing.state.adapterEnabled)
        let overshoot = plugged(66, charging: true, settings: settings, state: finishing.state)
        #expect(overshoot.macOSLimit == 63)
        #expect(overshoot.state.adapterEnabled == false)
        #expect(overshoot.activity == .stoppedOvercharge(63))
        let cut = plugged(66, charging: false, settings: settings, state: overshoot.state)
        #expect(cut.state.adapterEnabled == false)
        let back = plugged(63, charging: false, settings: settings, state: cut.state)
        #expect(back.state.adapterEnabled)
        #expect(back.macOSLimit == 63)
        #expect(back.activity == .sailingHold(63, resumeAt: 62))
    }

    @Test func sailingLevelFollowsTheChargeDownAndUpOnlyWhenIdle() {
        let settings = ChargeSettings.limit(70, sailing: 8)
        let start = plugged(67, charging: false, settings: settings, state: ControlState())
        let lower = plugged(66, charging: false, settings: settings, state: start.state)
        #expect(lower.macOSLimit == 66)
        let creep = plugged(67, charging: false, settings: settings, state: lower.state)
        #expect(creep.macOSLimit == 67)
        #expect(creep.state.adapterEnabled)
    }

    /// On battery inside the sailing band, macOS's limit is the charge itself, so plugging in
    /// does not start a charge macOS would then finish.
    @Test func onBatteryInsideTheBandTheMacOSLimitIsTheCharge() {
        func unplugged(_ percent: Int) -> ChargeDecision {
            ChargePolicy.decide(
                PolicyInput(
                    percent: percent, isPluggedIn: false, temperature: 30, canSetMacOSLimit: true,
                    macOSLimitFloor: 20),
                settings: .limit(70, sailing: 8), state: ControlState(), now: now)
        }
        #expect(unplugged(67).macOSLimit == 67)
        #expect(unplugged(70).macOSLimit == 70)
        #expect(unplugged(62).macOSLimit == 70)
        #expect(unplugged(50).macOSLimit == 70)
    }

    /// The rest of that case: macOS kept charging past 70%. Its limit is measured against its own
    /// charge figure, which can sit below the gauge, so it ends a point or two past 70%. That charge
    /// is left to finish on the charger and is not held: a hold would raise macOS's limit to the
    /// reading and start the next charge. Only a charge well past the limit cuts wall power.
    @Test func aChargeClimbingPastTheLimitIsNotHeld() {
        var settings = ChargeSettings.limit(70, sailing: 8)
        settings.autoDischarge = false
        func at(_ seconds: TimeInterval, _ percent: Int, charging: Bool, _ state: ControlState) -> ChargeDecision {
            ChargePolicy.decide(
                PolicyInput(
                    percent: percent, isPluggedIn: true, temperature: 30, canSetMacOSLimit: true,
                    isCharging: charging, macOSLimitFloor: 20),
                settings: settings, state: state, now: now.addingTimeInterval(seconds))
        }
        let holding = at(0, 70, charging: true, ControlState())
        let climbing = at(3, 72, charging: true, holding.state)
        #expect(climbing.state.holdLevel == nil)
        #expect(climbing.state.adapterEnabled)
        #expect(climbing.macOSLimit == 70)
        let settled = at(400, 72, charging: false, climbing.state)
        #expect(settled.state.holdLevel == nil)
        #expect(settled.state.adapterEnabled)
        #expect(settled.macOSLimit == 70)
        #expect(settled.activity == .holdingAbove(72))
        let runaway = at(403, 73, charging: true, settled.state)
        #expect(runaway.state.adapterEnabled == false)
        #expect(runaway.activity == .stoppedOvercharge(70))
        let back = at(900, 70, charging: false, runaway.state)
        #expect(back.state.adapterEnabled)
        #expect(back.macOSLimit == 70)
        #expect(back.activity == .holding(70))
    }

    /// The loop from the helper's log: limit 70%, sailing 10%, automatic discharge off. Each time
    /// wall power came back at 70%, macOS charged to 71%, the helper cut wall power and ran the Mac
    /// on battery back to 70%, every 20 minutes. Now the charge ends on the charger.
    @Test func macOSChargingAPointPastTheLimitDoesNotLoop() {
        var settings = ChargeSettings.limit(70, sailing: 10)
        settings.autoDischarge = false
        var state = ControlState(phase: .sailing)
        state.wasPluggedIn = true
        state.sailingLevel = 70
        state.lastLimit = 70
        state.lastAutoDischarge = false
        let reconnected = plugged(70, charging: true, settings: settings, state: state)
        #expect(reconnected.state.adapterEnabled)
        let past = plugged(71, charging: true, settings: settings, state: reconnected.state)
        #expect(past.state.adapterEnabled)
        #expect(past.state.overchargeCut == false)
        #expect(past.macOSLimit == 70)
        #expect(past.activity.isDraining == false)
    }

    /// With automatic discharge on, running on battery to take back a point macOS charged past the
    /// limit would only make macOS charge it again on reconnecting.
    @Test func autoDischargeLeavesMacOSsOwnOvershoot() {
        var state = ControlState(phase: .sailing)
        state.wasPluggedIn = true
        state.lastLimit = 70
        state.lastAutoDischarge = true
        let past = plugged(72, charging: false, settings: .limit(70, sailing: 10), state: state)
        #expect(past.state.adapterEnabled)
        #expect(past.macOSLimit == 70)
        let lowered = plugged(72, charging: false, settings: .limit(65, sailing: 10), state: past.state)
        #expect(lowered.state.adapterEnabled == false)
        #expect(lowered.activity == .aboveLimit(65))
    }

    @Test func aHoldFollowsARisingReadingOnlyOnceTheBatteryHasSettled() {
        var settings = ChargeSettings.limit(60, sailing: 5)
        settings.autoDischarge = false
        func at(_ seconds: TimeInterval, _ percent: Int, charging: Bool, _ state: ControlState) -> ChargeDecision {
            ChargePolicy.decide(
                PolicyInput(
                    percent: percent, isPluggedIn: true, temperature: 30, canSetMacOSLimit: true,
                    isCharging: charging, macOSLimitFloor: 20),
                settings: settings, state: state, now: now.addingTimeInterval(seconds))
        }
        let plugged = at(0, 75, charging: false, ControlState())
        #expect(plugged.state.holdLevel == 75)
        let charging = at(3, 75, charging: true, plugged.state)
        let gap = at(6, 76, charging: false, charging.state)
        #expect(gap.state.holdLevel == 75)
        let settledLater = at(400, 76, charging: false, gap.state)
        #expect(settledLater.state.holdLevel == 76)
    }

    @Test func autoDischargeOffBelow80HoldsTheCurrentCharge() {
        var settings = ChargeSettings.limit(60, sailing: 5)
        settings.autoDischarge = false
        let decision = below80(75, settings: settings)
        #expect(decision.state.adapterEnabled)
        #expect(decision.macOSLimit == 75)
        #expect(decision.activity == .holdingAbove(75))
    }

    @Test func refusedBelow80FallsBackToWallPower() {
        let settings = ChargeSettings.limit(60, sailing: 5)
        let decision = native(60, settings: settings)
        #expect(decision.state.adapterEnabled == false)
        #expect(decision.macOSLimit == 80)
    }

    @Test func macOSLimitFollowsTheSettingOnBattery() {
        let decision = ChargePolicy.decide(
            PolicyInput(percent: 78, isPluggedIn: false, temperature: 30, canSetMacOSLimit: true, macOSLimitFloor: 20),
            settings: .limit(85, sailing: 5), state: ControlState(), now: now)
        #expect(decision.activity == .onBattery)
        #expect(decision.macOSLimit == 85)
        #expect(decision.state.adapterEnabled)
    }

    func plugged(_ percent: Int, charging: Bool, settings: ChargeSettings, state: ControlState) -> ChargeDecision {
        ChargePolicy.decide(
            PolicyInput(
                percent: percent, isPluggedIn: true, temperature: 30, canSetMacOSLimit: true, isCharging: charging,
                macOSLimitFloor: 20),
            settings: settings, state: state, now: now)
    }

    @Test func automaticCalibrationStartsTwoMonthsAfterItIsTurnedOn() {
        var settings = ChargeSettings.limit(70, sailing: 5)
        settings.calibrateEveryMonths = 2
        func at(_ days: Double, _ percent: Int, pluggedIn: Bool = true, _ state: ControlState) -> ChargeDecision {
            ChargePolicy.decide(
                PolicyInput(percent: percent, isPluggedIn: pluggedIn, temperature: 30),
                settings: settings, state: state, now: now.addingTimeInterval(days * 24 * 60 * 60))
        }
        let turnedOn = at(0, 70, ControlState())
        #expect(turnedOn.state.calibrationCountedFrom == now)
        #expect(turnedOn.state.mode == .automatic)
        let early = at(59, 70, turnedOn.state)
        #expect(early.state.mode == .automatic)
        let unplugged = at(61, 70, pluggedIn: false, early.state)
        #expect(unplugged.state.mode == .automatic)
        let due = at(61, 70, unplugged.state)
        #expect(due.state.mode == .calibrate(.draining, since: now.addingTimeInterval(61 * 24 * 60 * 60)))
        #expect(due.event?.hasPrefix("automatic calibration started") == true)
        #expect(due.state.adapterEnabled == false)
    }

    /// The next one counts from when the last one ends, also when it was started by hand or stopped.
    @Test func automaticCalibrationCountsFromTheLastCalibration() {
        var settings = ChargeSettings.limit(70, sailing: 5)
        settings.calibrateEveryMonths = 2
        var state = ControlState(mode: .calibrate(.holding, since: now))
        state.calibrationCountedFrom = now.addingTimeInterval(-90 * 24 * 60 * 60)
        let finished = ChargePolicy.decide(
            PolicyInput(percent: 100, isPluggedIn: true, temperature: 30), settings: settings, state: state,
            now: now.addingTimeInterval(ChargePolicy.calibrationHold))
        #expect(finished.state.mode == .automatic)
        #expect(finished.state.calibrationCountedFrom == now.addingTimeInterval(ChargePolicy.calibrationHold))
        let nextDay = ChargePolicy.decide(
            PolicyInput(percent: 80, isPluggedIn: true, temperature: 30), settings: settings, state: finished.state,
            now: now.addingTimeInterval(24 * 60 * 60))
        #expect(nextDay.state.mode == .automatic)
    }

    @Test func automaticCalibrationIsEveryTwoOrThreeMonths() {
        let json = #"{"limit":70,"calibrateEveryMonths":7}"#
        let settings = try? Coding.decode(ChargeSettings.self, from: Data(json.utf8))
        #expect(settings?.calibrateEveryMonths == 3)
        let old = try? Coding.decode(ChargeSettings.self, from: Data(#"{"limit":70}"#.utf8))
        #expect(old?.calibrateEveryMonths == nil)
    }

    @Test func turningAutomaticCalibrationOffForgetsTheCount() {
        var state = ControlState()
        state.calibrationCountedFrom = now.addingTimeInterval(-90 * 24 * 60 * 60)
        let off = decide(70, settings: .limit(70, sailing: 5), state: state)
        #expect(off.state.calibrationCountedFrom == nil)
        #expect(off.state.mode == .automatic)
    }

    /// macOS's occasional charge to 100%: the battery keeps charging well past the limit.
    @Test func chargingPastTheLimitCutsWallPowerUntilBackAtIt() {
        var settings = ChargeSettings.limit(80, sailing: 5)
        settings.autoDischarge = false
        let atLimit = plugged(80, charging: false, settings: settings, state: ControlState())
        #expect(atLimit.state.adapterEnabled)
        let finishing = plugged(82, charging: true, settings: settings, state: atLimit.state)
        #expect(finishing.state.adapterEnabled)
        let overshoot = plugged(83, charging: true, settings: settings, state: finishing.state)
        #expect(overshoot.state.holdLevel == nil)
        #expect(overshoot.state.lastLimit == 80)
        #expect(overshoot.state.adapterEnabled == false)
        #expect(overshoot.activity == .stoppedOvercharge(80))
        let draining = plugged(82, charging: false, settings: settings, state: overshoot.state)
        #expect(draining.state.adapterEnabled == false)
        let back = plugged(80, charging: false, settings: settings, state: draining.state)
        #expect(back.state.adapterEnabled)
        #expect(back.state.overchargeCut == false)
    }

    /// After a restart the saved state says plugged in, and the charge is 61% with a 60% limit:
    /// hold at 61% instead of cutting wall power.
    @Test func helperStartAboveTheLimitHolds() {
        var settings = ChargeSettings.limit(60, sailing: 5)
        settings.autoDischarge = false
        var saved = ControlState()
        saved.wasPluggedIn = false
        saved.lastLimit = 60
        saved.lastAutoDischarge = false
        let decision = plugged(61, charging: false, settings: settings, state: saved)
        #expect(decision.state.holdLevel == 61)
        #expect(decision.state.adapterEnabled)
        #expect(decision.activity == .holdingAbove(61))
    }

    /// macOS stopped charging a percent past the limit: not an overshoot to discharge from, and
    /// macOS's limit stays where macOS stopped, so it does not start another charge.
    @Test func restingPastTheLimitHolds() {
        var settings = ChargeSettings.limit(60, sailing: 5)
        settings.autoDischarge = false
        let atLimit = plugged(60, charging: true, settings: settings, state: ControlState())
        let past = plugged(61, charging: false, settings: settings, state: atLimit.state)
        #expect(past.state.adapterEnabled)
        #expect(past.activity == .holdingAbove(61))
        let settled = ChargePolicy.decide(
            PolicyInput(
                percent: 61, isPluggedIn: true, temperature: 30, canSetMacOSLimit: true, isCharging: false,
                macOSLimitFloor: 20),
            settings: settings, state: past.state, now: now.addingTimeInterval(ChargePolicy.settledAfter))
        #expect(settled.state.holdLevel == nil)
        #expect(settled.macOSLimit == 60)
        #expect(settled.state.adapterEnabled)
        #expect(settled.activity == .holdingAbove(61))
    }

    /// After a restart the gauge read 62% while the hold was 61%; macOS's limit at 61% discharged
    /// the battery at 24 W. The hold follows the reading while the battery is not charging.
    @Test func holdFollowsTheGaugeUpWhenNotCharging() {
        var settings = ChargeSettings.limit(50, sailing: 5)
        settings.autoDischarge = false
        var held = ControlState(phase: .holdingAbove(61))
        held.wasPluggedIn = true
        held.lastLimit = 50
        held.lastAutoDischarge = false
        let drifted = plugged(62, charging: false, settings: settings, state: held)
        #expect(drifted.state.holdLevel == 62)
        #expect(drifted.macOSLimit == 62)
        #expect(drifted.state.adapterEnabled)
        let charging = plugged(63, charging: true, settings: settings, state: drifted.state)
        #expect(charging.state.holdLevel == 62)
        #expect(charging.state.adapterEnabled == false)
    }

    @Test func plugInAboveTheLimitStillHolds() {
        var settings = ChargeSettings.limit(80, sailing: 5)
        settings.autoDischarge = false
        let unplugged = ChargePolicy.decide(
            PolicyInput(percent: 90, isPluggedIn: false, temperature: 30, canSetMacOSLimit: true, macOSLimitFloor: 20),
            settings: settings, state: ControlState(), now: now)
        let pluggedIn = plugged(90, charging: false, settings: settings, state: unplugged.state)
        #expect(pluggedIn.state.holdLevel == 90)
        #expect(pluggedIn.state.adapterEnabled)
        #expect(pluggedIn.macOSLimit == 90)
    }

    /// macOS has no 100% limit: asking for it switches the limit off, which is what Top Up,
    /// Calibrate and a 100% limit need.
    @Test func macOSLimitAtFullMeansOff() {
        #expect(MacOSLimitTarget.isMet(by: false, at: 80, for: 100))
        #expect(MacOSLimitTarget.isMet(by: true, at: 80, for: 100) == false)
        #expect(MacOSLimitTarget.isMet(by: true, at: 100, for: 100) == false)
        #expect(MacOSLimitTarget.isMet(by: true, at: 50, for: 50))
        #expect(MacOSLimitTarget.isMet(by: false, at: 50, for: 50) == false)
        #expect(MacOSLimitTarget.isMet(by: true, at: 80, for: 50) == false)
    }

    @Test func topUpAsksMacOSForFull() {
        var settings = ChargeSettings.limit(50, sailing: 5)
        settings.autoDischarge = false
        let decision = plugged(44, charging: true, settings: settings, state: ControlState(mode: .topUp))
        #expect(decision.macOSLimit == 100)
        #expect(decision.activity == .toppingUp)
    }

    @Test func autoDischargeIsOffByDefault() {
        #expect(ChargeSettings().autoDischarge == false)
    }
}

extension ChargeSettings {
    /// Automatic discharge on, so tests above the limit exercise draining unless they turn it off.
    static func limit(_ limit: Int, sailing: Int) -> ChargeSettings {
        var settings = ChargeSettings()
        settings.limit = limit
        settings.sailing = sailing
        settings.autoDischarge = true
        return settings
    }
}
