import Foundation

/// What `launchctl print system/<label>` says about the helper's job, as much as the app needs.
nonisolated struct LaunchdJob: Equatable {
    /// How many times launchd has started the job since it loaded it.
    var runs: Int
    var isRunning: Bool

    /// Reads launchctl's `runs = N` and `state = …` lines; none for output without them.
    init?(printOutput: String) {
        var runs: Int?
        var state: String?
        for line in printOutput.split(separator: "\n") {
            let parts = line.split(separator: "=", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespaces)
            }
            guard parts.count == 2 else { continue }
            if parts[0] == "runs", runs == nil { runs = Int(parts[1]) }
            if parts[0] == "state", state == nil { state = parts[1] }
        }
        guard let runs, let state else { return nil }
        self.init(runs: runs, isRunning: state == "running")
    }

    init(runs: Int, isRunning: Bool) {
        self.runs = runs
        self.isRunning = isRunning
    }

    /// Loaded, but launchd hasn't started it yet. At boot launchd can hold a daemon back for a
    /// minute or more after loading it, and starts it later by itself.
    var isWaitingToStart: Bool { runs == 0 && !isRunning }

    /// Started and not exited, or about to be started: either way the helper may still answer. Just
    /// after the Mac starts up, a running helper can take a minute or more to answer while the Mac
    /// is busy.
    var mayStillAnswer: Bool { isRunning || isWaitingToStart }
}

/// How long the app waits for a helper that doesn't answer before saying it stopped.
nonisolated enum HelperWait {
    /// A helper that exited restarts within seconds after an install or an update.
    static let restartGrace: TimeInterval = 20
    /// A helper launchd is running or hasn't started yet, as just after the Mac starts up.
    static let startGrace: TimeInterval = 180

    /// Whether a helper that hasn't answered for `unreachableFor` seconds has stopped, given what
    /// launchd says about its job (none when launchd couldn't be asked).
    static func hasStopped(unreachableFor: TimeInterval, job: LaunchdJob?) -> Bool {
        let grace = job?.mayStillAnswer == true ? startGrace : restartGrace
        return unreachableFor > grace
    }
}
