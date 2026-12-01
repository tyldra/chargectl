import Darwin
import Foundation
import Testing

@Suite struct DetachedProcessTests {
    /// Uninstall's cleanup outlives the app only outside the app's process group: launchd ends
    /// the processes left in it when the app quits.
    @Test func startsInASessionOfItsOwn() throws {
        let marker = FileManager.default.temporaryDirectory.appendingPathComponent("detached-\(UUID())")
        defer { try? FileManager.default.removeItem(at: marker) }
        let pid = try #require(
            DetachedProcess.run(["/bin/sh", "-c", "echo ok > \"$1\"; sleep 2", "test", marker.path]))
        #expect(getpgid(pid) == pid)
        #expect(getpgid(pid) != getpgrp())
        #expect(getsid(pid) == pid)
        for _ in 0..<40 where !FileManager.default.fileExists(atPath: marker.path) { usleep(50_000) }
        #expect((try? String(contentsOf: marker, encoding: .utf8)) == "ok\n")
        kill(pid, SIGTERM)
    }

    @Test func reportsAProgramThatCannotStart() {
        #expect(DetachedProcess.run(["/nonexistent/program"]) == nil)
        #expect(DetachedProcess.run([]) == nil)
    }
}
