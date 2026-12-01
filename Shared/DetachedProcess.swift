import Darwin
import Foundation

/// Starts a program in a session of its own, so it keeps running after this process quits.
///
/// When an app quits, launchd ends every process left in the app's process group; one started
/// with Process is in it. Uninstall's cleanup runs after the app has quit, so it must leave.
nonisolated enum DetachedProcess {
    /// Runs `arguments` (the program's path first) with no input or output, in a new session.
    /// Returns its process ID, or nil when it could not start.
    @discardableResult
    static func run(_ arguments: [String]) -> pid_t? {
        guard let program = arguments.first else { return nil }
        var attributes = posix_spawnattr_t(nil as OpaquePointer?)
        posix_spawnattr_init(&attributes)
        defer { posix_spawnattr_destroy(&attributes) }
        posix_spawnattr_setflags(&attributes, Int16(POSIX_SPAWN_SETSID))
        var actions = posix_spawn_file_actions_t(nil as OpaquePointer?)
        posix_spawn_file_actions_init(&actions)
        defer { posix_spawn_file_actions_destroy(&actions) }
        for descriptor: Int32 in [0, 1, 2] {
            posix_spawn_file_actions_addopen(&actions, descriptor, "/dev/null", O_RDWR, 0)
        }
        let argv: [UnsafeMutablePointer<CChar>?] = arguments.map { strdup($0) } + [nil]
        defer {
            for argument in argv { free(argument) }
        }
        var pid: pid_t = 0
        guard posix_spawn(&pid, program, &actions, &attributes, argv, environ) == 0 else { return nil }
        return pid
    }
}
