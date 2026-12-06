import Foundation
import Testing

@Suite struct HelperWaitTests {
    @Test func readsAJobLaunchdHasNotStartedYet() {
        let output = """
            system/com.tyldra.chargectl.daemon = {
            \tactive count = 0
            \tstate = not running
            \truns = 0
            \tlast exit code = (never exited)
            }
            """
        let job = LaunchdJob(printOutput: output)
        #expect(job == LaunchdJob(runs: 0, isRunning: false))
        #expect(job?.isWaitingToStart == true)
    }

    @Test func readsARunningJob() {
        let output = "\tstate = running\n\truns = 1\n\timmediate reason = speculative\n"
        #expect(LaunchdJob(printOutput: output) == LaunchdJob(runs: 1, isRunning: true))
        #expect(LaunchdJob(printOutput: output)?.isWaitingToStart == false)
    }

    @Test func readsNothingFromAnError() {
        #expect(LaunchdJob(printOutput: "Bad request.\nCould not find service") == nil)
    }

    /// Just after a restart, launchd loaded the job but started it only a minute later; the app
    /// called it stopped after 20 seconds and offered to install it again.
    @Test func waitsLongerForAHelperLaunchdHasNotStarted() {
        let waiting = LaunchdJob(runs: 0, isRunning: false)
        #expect(HelperWait.hasStopped(unreachableFor: 60, job: waiting) == false)
        #expect(HelperWait.hasStopped(unreachableFor: 200, job: waiting))
    }

    @Test func aHelperThatRanAndStoppedAnsweringIsStoppedAfterTheShortGrace() {
        #expect(HelperWait.hasStopped(unreachableFor: 10, job: LaunchdJob(runs: 2, isRunning: false)) == false)
        #expect(HelperWait.hasStopped(unreachableFor: 30, job: LaunchdJob(runs: 2, isRunning: false)))
        #expect(HelperWait.hasStopped(unreachableFor: 30, job: LaunchdJob(runs: 1, isRunning: true)))
        #expect(HelperWait.hasStopped(unreachableFor: 30, job: nil))
    }
}
