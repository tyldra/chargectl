import Foundation
import os

/// Removes what older versions left in this user's Library and preferences and this version no
/// longer uses (Leftovers.retired), on the first launch of a new version. Shows nothing: what it
/// removed and what failed go to the system log, and a failure is tried again on the next launch.
enum UserLeftovers {
    /// Off the main thread, so a slow disk never holds up the menu bar.
    static func removeInBackground() {
        let key = PreferenceKey.dataVersion
        Task.detached(priority: .utility) { remove(dataVersionKey: key) }
    }

    nonisolated private static func remove(dataVersionKey key: String) {
        let defaults = UserDefaults.standard
        let logger = Logger(subsystem: DaemonIdentity.appIdentifier, category: "leftovers")
        let library = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library").path
        guard
            let report = Leftovers.cleanUp(
                owner: .user, dataVersion: defaults.string(forKey: key),
                current: DaemonIdentity.version, files: SystemFiles(), preferences: AppPreferences(), library: library,
                inUse: [Bundle.main.bundlePath],
                saveDataVersion: { defaults.set($0, forKey: key) })
        else { return }
        for item in report.removed { logger.info("removed \(item, privacy: .public), left by an older version") }
        for failure in report.failed {
            logger.error("could not remove what an older version left: \(failure, privacy: .public)")
        }
    }
}

/// The app's own preferences domain, not the defaults it inherits from the system.
nonisolated private struct AppPreferences: LeftoverPreferences {
    func contains(_ key: String) -> Bool {
        UserDefaults.standard.persistentDomain(forName: DaemonIdentity.appIdentifier)?[key] != nil
    }

    func remove(_ key: String) {
        UserDefaults.standard.removeObject(forKey: key)
    }
}
