import Darwin
import Foundation

/// What older versions of Chargectl created and this one no longer uses, and the cleanup that
/// removes it after an update. This is the one list: a change that stops using a file, folder or
/// preference key adds it to retired, with the version that dropped it, in the same pull request.
///
/// - The helper removes the root items, as root, on its first start of a new version
///   (ChargeController). The app removes the user's items on its first launch of a new version
///   (UserLeftovers). Each keeps its own data version: the version whose cleanup last finished.
/// - Anything still needed is moved or converted before this runs; the cleanup only removes.
/// - Uninstall removes the same items: HelperInstall.removeCommand, ServiceInstaller.removeAll,
///   UninstallCleanup.libraryItems, scripts/uninstall.sh and the cask's zap in scripts/cask.sh
///   (UninstallCleanupTests checks them).
nonisolated enum Leftovers {
    enum Owner: Sendable {
        /// The signed-in user: removed by the app.
        case user
        /// Root: removed by the helper.
        case root
    }

    enum Item: Hashable, Sendable {
        /// A file or folder: an absolute path for root, a path inside ~/Library for the user.
        case file(String)
        /// A key in the app's preferences.
        case preference(String)
    }

    struct Retired: Hashable, Sendable {
        let item: Item
        let owner: Owner
        /// The first version that no longer uses it.
        let droppedIn: String
    }

    static let retired: [Retired] = [
        // 0.2.0 to 0.2.4 copied the helper here, named after its label; Login Items listed it as
        // "com.tyldra.chargectl.daemon". 0.2.5 moved it to HelperInstall.programPath.
        Retired(item: .file(HelperInstall.legacyProgramPath), owner: .root, droppedIn: "0.2.5"),
        Retired(item: .file("\(HelperInstall.legacyProgramPath).new"), owner: .root, droppedIn: "0.2.5"),
        // Turned the percentage beside the ring on and off. AppModel reads it into the menu bar
        // layout (MenuBarLayout) before this cleanup runs.
        Retired(item: .preference("showPercentage"), owner: .user, droppedIn: "0.5.0"),
    ]

    /// The root items, for uninstall.
    static var rootPaths: [String] {
        retired.compactMap { entry in
            guard entry.owner == .root, case .file(let path) = entry.item else { return nil }
            return path
        }
    }

    /// The user's files and folders, relative to ~/Library, for uninstall.
    static var libraryItems: [String] {
        retired.compactMap { entry in
            guard entry.owner == .user, case .file(let path) = entry.item else { return nil }
            return path
        }
    }

    /// The only folders a root item may be in.
    static let rootFolders = [
        "/Library/PrivilegedHelperTools", "/Library/LaunchDaemons", "/Library/Application Support/Chargectl",
    ]

    /// The names Chargectl gives what it creates. Outside Chargectl's own folder, an item's path
    /// must have one in a component below its folder, so a mistake in the list cannot reach anyone
    /// else's files.
    private static let ownNames = ["com.tyldra.chargectl", "Chargectl", "chargectl"]

    /// What one cleanup removed, and what it could not, with the reason. A failed item is tried
    /// again on the next start.
    struct Report: Equatable, Sendable {
        var removed: [String] = []
        var failed: [String] = []

        static func + (lhs: Report, rhs: Report) -> Report {
            Report(removed: lhs.removed + rhs.removed, failed: lhs.failed + rhs.failed)
        }
    }

    /// Removes owner's retired items when the stored data version is not this version, then
    /// stores this version, but only when nothing failed, so a failure is retried on the next
    /// start. nil when the data version is current and nothing was done. Never throws: it runs
    /// at launch, which must go on whatever happens here.
    /// - Parameters:
    ///   - library: the user's Library folder, for user items.
    ///   - root: prefixed to root items' paths; empty except in tests.
    ///   - inUse: paths this version runs from; never removed, whatever the list says.
    static func cleanUp(
        owner: Owner, dataVersion: String?, current: String, files: any LeftoverFiles,
        preferences: (any LeftoverPreferences)?, library: String, root: String = "", inUse: Set<String>,
        items: [Retired] = retired, saveDataVersion: (String) -> Void
    ) -> Report? {
        guard dataVersion != current else { return nil }
        var report = Report()
        for entry in items where entry.owner == owner {
            switch entry.item {
            case .file(let path):
                guard let place = place(of: entry, library: library, root: root) else {
                    report.failed.append("\(path): not in Chargectl's own folders")
                    continue
                }
                if inUse.contains(place.path) {
                    report.failed.append("\(place.path): in use")
                    continue
                }
                remove(place, files: files, into: &report)
            case .preference(let key):
                guard let preferences else {
                    report.failed.append("preference \(key): no preferences to remove it from")
                    continue
                }
                guard preferences.contains(key) else { continue }
                preferences.remove(key)
                if preferences.contains(key) {
                    report.failed.append("preference \(key): still set")
                } else {
                    report.removed.append("preference \(key)")
                }
            }
        }
        if report.failed.isEmpty { saveDataVersion(current) }
        return report
    }

    /// Files the helper's Store set aside as unreadable that keepSetAside no longer keeps.
    /// Removed on every start of the helper, not only after an update: a file damaged on every
    /// start would otherwise add one each time.
    static func trimSetAside(in folder: String, files: any LeftoverFiles) -> Report {
        var report = Report()
        let names: [String]
        do {
            guard try files.kind(at: folder) == .folder else { return report }
            names = try files.names(in: folder)
        } catch {
            report.failed.append("\(folder): \(error.localizedDescription)")
            return report
        }
        for name in setAsideToRemove(names) {
            remove(Place(base: folder, components: [name]), files: files, into: &report)
        }
        return report
    }

    /// How many unreadable copies of each file are kept: the newest, so the latest damage can be
    /// looked at or recovered. A count rather than an age, so a wrong clock never removes the
    /// only copy of a recent failure.
    static let keepSetAside = 3

    /// The names among names that are copies Store set aside, "<file>.json.unreadable-<seconds>",
    /// beyond the newest keep of each file.
    static func setAsideToRemove(_ names: [String], keep: Int = keepSetAside) -> [String] {
        var byFile: [String: [(name: String, time: Int)]] = [:]
        for name in names {
            let parts = name.components(separatedBy: ".json.unreadable-")
            guard parts.count == 2, !parts[0].isEmpty, parts[0].allSatisfy({ $0.isLetter && $0.isASCII }),
                !parts[1].isEmpty, parts[1].allSatisfy({ $0.isASCII && $0.isNumber }), let time = Int(parts[1])
            else { continue }
            byFile[parts[0], default: []].append((name, time))
        }
        return byFile.values.flatMap { copies in
            copies.sorted { ($0.time, $0.name) > ($1.time, $1.name) }.dropFirst(keep).map(\.name)
        }.sorted()
    }

    /// Where an item is: the folder it must be under, and the path below it.
    struct Place: Equatable {
        let base: String
        let components: [String]
        var path: String { ([base] + components).joined(separator: "/") }
    }

    /// nil unless the item is an exact path, under its owner's folder, with Chargectl's name.
    static func place(of entry: Retired, library: String, root: String = "") -> Place? {
        guard case .file(let path) = entry.item else { return nil }
        let base: String
        let relative: String
        var isOwnFolder = false
        switch entry.owner {
        case .root:
            guard let folder = rootFolders.first(where: { path.hasPrefix($0 + "/") }) else { return nil }
            base = root + folder
            relative = String(path.dropFirst(folder.count + 1))
            isOwnFolder = folder.hasSuffix("/Chargectl")
        case .user:
            guard !library.isEmpty, !path.hasPrefix("/") else { return nil }
            base = library
            relative = path
        }
        let components = relative.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard !components.isEmpty, components.allSatisfy({ !$0.isEmpty && $0 != "." && $0 != ".." }),
            entry.owner == .root || components.count >= 2,
            isOwnFolder || components.contains(where: { component in ownNames.contains { component.hasPrefix($0) } })
        else { return nil }
        return Place(base: base, components: components)
    }

    /// Removes place without following a symbolic link: the folders on the way must be real
    /// folders, and a link at the end is removed itself, never what it points to.
    private static func remove(_ place: Place, files: any LeftoverFiles, into report: inout Report) {
        do {
            var path = place.base
            guard let baseKind = try files.kind(at: path) else { return }
            guard baseKind == .folder else {
                report.failed.append("\(place.path): \(path) is not a folder")
                return
            }
            for component in place.components.dropLast() {
                path += "/" + component
                guard let kind = try files.kind(at: path) else { return }
                guard kind == .folder else {
                    report.failed.append("\(place.path): \(path) is not a folder")
                    return
                }
            }
            guard try files.kind(at: place.path) != nil else { return }
            try files.remove(place.path)
            report.removed.append(place.path)
        } catch {
            report.failed.append("\(place.path): \(error.localizedDescription)")
        }
    }
}

/// What is at a path, without following a symbolic link.
nonisolated enum LeftoverKind: Sendable {
    case file
    case folder
    case link
}

/// The file system, as the cleanup sees it; tests use a fake.
nonisolated protocol LeftoverFiles {
    /// nil when nothing is there.
    func kind(at path: String) throws -> LeftoverKind?
    /// Removes a file, a folder with what is in it, or a link itself.
    func remove(_ path: String) throws
    func names(in folder: String) throws -> [String]
}

/// The app's preferences, as the cleanup sees them; tests use a fake.
nonisolated protocol LeftoverPreferences {
    /// Whether the key is set in the app's own preferences.
    func contains(_ key: String) -> Bool
    func remove(_ key: String)
}

nonisolated struct SystemFiles: LeftoverFiles {
    func kind(at path: String) throws -> LeftoverKind? {
        var info = stat()
        guard lstat(path, &info) == 0 else {
            let code = errno
            if code == ENOENT || code == ENOTDIR { return nil }
            throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
        }
        switch info.st_mode & S_IFMT {
        case S_IFLNK: return .link
        case S_IFDIR: return .folder
        default: return .file
        }
    }

    /// FileManager removes a link itself and does not follow links inside a folder.
    func remove(_ path: String) throws {
        try FileManager.default.removeItem(atPath: path)
    }

    func names(in folder: String) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: folder)
    }
}
