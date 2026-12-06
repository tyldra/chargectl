import Darwin
import Foundation
import Testing

@Suite struct DetachedProcessTests {
    /// Uninstall's cleanup outlives the app only outside the app's process group: launchd ends
    /// the processes left in it when the app quits.
    @Test(.timeLimit(.minutes(1))) func startsInASessionOfItsOwn() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("detached-\(UUID())")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let gate = folder.appendingPathComponent("gate")
        let marker = folder.appendingPathComponent("marker")
        try #require(mkfifo(gate.path, 0o600) == 0)
        // The program waits at the gate, so it is still running while its session is checked.
        let pid = try #require(
            DetachedProcess.run([
                "/bin/sh", "-c", "read -r _ < \"$1\"; echo ok > \"$2\"", "test", gate.path, marker.path,
            ]))
        var reaped = false
        defer {
            if !reaped {
                kill(pid, SIGKILL)
                waitpid(pid, nil, 0)
            }
        }
        #expect(getpgid(pid) == pid)
        #expect(getpgid(pid) != getpgrp())
        #expect(getsid(pid) == pid)
        // Opening the gate waits for the program to open it too; then it writes the marker and exits.
        let writer = open(gate.path, O_WRONLY)
        try #require(writer >= 0)
        #expect(Darwin.write(writer, "\n", 1) == 1)
        close(writer)
        var status: Int32 = 0
        #expect(waitpid(pid, &status, 0) == pid)
        reaped = true
        #expect(try String(contentsOf: marker, encoding: .utf8) == "ok\n")
    }

    @Test func reportsAProgramThatCannotStart() {
        #expect(DetachedProcess.run(["/nonexistent/program"]) == nil)
        #expect(DetachedProcess.run([]) == nil)
    }
}
