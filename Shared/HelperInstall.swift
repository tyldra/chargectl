import Foundation

/// The helper as a launchd daemon installed with the administrator password, the route for
/// builds without an Apple team (see ServiceInstaller).
///
/// launchd runs a root-owned copy of the helper in /Library/PrivilegedHelperTools, never the copy
/// inside Chargectl.app: the app belongs to the user who installed it, so anything running as that
/// user could replace the file there and have launchd run it as root. The copy is told where the
/// app is, so it can follow the app's updates and notice when the app is deleted.
nonisolated enum HelperInstall {
    static let plistPath = "/Library/LaunchDaemons/\(DaemonIdentity.machService).plist"
    static let folder = "/Library/PrivilegedHelperTools"
    /// The helper's file name, in the app and in folder. Login Items names a launchd job that
    /// belongs to no Apple team after its program's file, so this is the name it shows.
    static let programName = "Chargectl Service"
    static let programPath = "\(folder)/\(programName)"
    /// Where a new copy is written before it is checked and moved over programPath.
    static let stagingPath = "\(programPath).new"
    /// The copy 0.2.0 to 0.2.4 installed, named after the label. Login Items showed it as
    /// "com.tyldra.chargectl.daemon" with a blank document icon, reading ".daemon" as a file type.
    static let legacyProgramPath = "\(folder)/\(DaemonIdentity.machService)"
    /// Every file a plist install of this version may put in folder. Older versions' copies are
    /// in Leftovers.rootPaths.
    static let programFiles = [programPath, stagingPath]

    /// The helper inside a copy of Chargectl.app.
    static func bundledProgram(app: String) -> String {
        "\(app)/Contents/MacOS/\(programName)"
    }

    /// The app a bundled helper belongs to: Chargectl.app/Contents/MacOS/Chargectl Service.
    static func app(containing program: String) -> String {
        URL(fileURLWithPath: program).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().path
    }

    static func plist(app: String) -> [String: Any] {
        [
            "Label": DaemonIdentity.machService,
            "ProgramArguments": [programPath, "--app", app],
            "AssociatedBundleIdentifiers": [DaemonIdentity.appIdentifier],
            "MachServices": [DaemonIdentity.machService: true],
            "RunAtLoad": true,
            "KeepAlive": true,
            "ProcessType": "Background",
        ]
    }

    /// Shell commands, run as root, that copy the helper out of the app, write the plist and start
    /// the job. Stops a loaded copy first and waits until launchd has let go of it: bootout
    /// returns early, and bootstrapping too soon fails with "Bootstrap failed: 5". Unregistering an
    /// SMAppService copy leaves the label disabled, which also makes bootstrap fail, hence the
    /// enable.
    static func installCommand(app: String) -> String {
        let data =
            (try? PropertyListSerialization.data(fromPropertyList: plist(app: app), format: .xml, options: 0))
            ?? Data()
        let job = "system/\(DaemonIdentity.machService)"
        let staging = quote(stagingPath)
        return [
            "/bin/launchctl bootout \(job) 2>/dev/null",
            "for i in $(/usr/bin/jot 20); do /bin/launchctl print \(job) >/dev/null 2>&1 || break; /bin/sleep 0.25; done",
            "[ -d \(folder) ] || { /bin/mkdir -p \(folder) && /usr/sbin/chown root:wheel \(folder) && /bin/chmod 1755 \(folder); }",
            "/bin/rm -f \(staging)",
            "{ /usr/bin/ditto \(quote(bundledProgram(app: app))) \(staging) && /usr/sbin/chown root:wheel \(staging)"
                + " && /bin/chmod 755 \(staging) && /usr/bin/xattr -c \(staging) && /bin/mv -f \(staging) \(quote(programPath)); }"
                + " || { echo 'The helper could not be copied.' >&2; exit 1; }",
            "/bin/rm -rf \(Leftovers.rootPaths.map(quote).joined(separator: " "))",
            "/bin/echo \(data.base64EncodedString()) | /usr/bin/base64 -D > \(plistPath)",
            "/usr/sbin/chown root:wheel \(plistPath)",
            "/bin/chmod 644 \(plistPath)",
            "/bin/launchctl enable \(job)",
            "for attempt in 1 2 3; do /bin/launchctl bootstrap system \(plistPath) 2>/dev/null && break; /bin/launchctl print \(job) >/dev/null 2>&1 && break; /bin/sleep 1; /bin/launchctl bootout \(job) 2>/dev/null; /bin/launchctl enable \(job); done",
            "/bin/launchctl print \(job) >/dev/null 2>&1 || { echo 'launchd did not start the helper' >&2; exit 1; }",
        ].joined(separator: "; ")
    }

    /// Stops the job, hands charging back to macOS, and deletes the job's plist and program, and what
    /// older versions left (Leftovers). Run as root.
    static var removeCommand: String {
        "/bin/launchctl bootout system/\(DaemonIdentity.machService) 2>/dev/null; \(restoreCommand(programs: installedPrograms)); /bin/rm -f \(plistPath) \(programFiles.map(quote).joined(separator: " ")); /bin/rm -rf \(Leftovers.rootPaths.map(quote).joined(separator: " "))"
    }

    /// Shown when removing the helper stops because wall power may still be cut.
    static let stillCutMessage =
        "Wall power could not be reconnected, so nothing was removed. Try again. If it keeps failing, move Chargectl to the Trash, and the helper removes everything within a few minutes."

    /// The root-owned copies of the helper a plist install runs, the current one first.
    static let installedPrograms = [programPath, legacyProgramPath]

    /// The copies of the helper that can hand charging back. The one in the app belongs to the user,
    /// so root runs it only when there is no other, as with an SMAppService helper.
    static func restorePrograms(app: String) -> [String] {
        installedPrograms + [bundledProgram(app: app)]
    }

    /// Runs the first of `programs` that is there with --restore, as root, for a helper that is not
    /// running or did not answer. Ends the whole command when that helper says wall power may still be
    /// cut (status 1), so its files stay, after `restart` put the stopped helper back to work. A helper
    /// that cannot run at all does not block the removal.
    static func restoreCommand(programs: [String], restart: String = restartCommand) -> String {
        "for helper in \(programs.map(quote).joined(separator: " ")); do [ -x \"$helper\" ] || continue; \"$helper\" --restore 2>/dev/null;"
            + " [ $? -ne 1 ] || { echo '\(stillCutMessage)' >&2; \(restart); exit 1; }; break; done"
    }

    /// Loads the job of a plist install again. The removal stopped it, but it has to keep trying to
    /// reconnect wall power, and only a running helper notices that the app was deleted. launchd
    /// refuses for a moment after bootout.
    static var restartCommand: String {
        "if [ -f \(plistPath) ]; then /bin/launchctl enable system/\(DaemonIdentity.machService);"
            + " for attempt in 1 2 3 4 5; do /bin/launchctl bootstrap system \(plistPath) 2>/dev/null && break; /bin/sleep 1; done; fi"
    }

    /// Whether any copy of the helper, or anything an older version left, is still there.
    static var programExists: Bool {
        (programFiles + Leftovers.rootPaths).contains { FileManager.default.fileExists(atPath: $0) }
    }

    /// A shell word that stands for exactly text.
    static func quote(_ text: String) -> String {
        "'" + text.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }
}
