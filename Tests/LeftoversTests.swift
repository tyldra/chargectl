import Foundation
import Testing

/// The cleanup that removes what older versions left, against a fake file system and fake
/// preferences, and once against a real folder in the temporary directory for symbolic links.
@Suite struct LeftoversTests {
    private static let legacy = HelperInstall.legacyProgramPath
    private static let tools = HelperInstall.folder
    private static let data = "/Library/Application Support/Chargectl"

    /// What a Mac updated from 0.2.0, the oldest version with retired items, still has.
    private func macFrom020() -> FakeFiles {
        let files = FakeFiles()
        files.folders(["/Library", Self.tools, "/Library/LaunchDaemons", "/Library/Application Support", Self.data])
        files.add([Self.legacy, Self.legacy + ".new", HelperInstall.programPath, HelperInstall.plistPath])
        files.add(["settings.json", "history.jsonl", "logs.jsonl", "daily.jsonl"].map { Self.data + "/" + $0 })
        return files
    }

    private func cleanUp(
        _ files: FakeFiles, owner: Leftovers.Owner = .root, from stored: String?, inUse: Set<String> = [],
        preferences: FakePreferences? = nil, items: [Leftovers.Retired] = Leftovers.retired,
        saved: inout String?
    ) -> Leftovers.Report? {
        var newVersion: String?
        let report = Leftovers.cleanUp(
            owner: owner, dataVersion: stored, current: "0.3.13", files: files, preferences: preferences,
            library: "/Users/someone/Library", inUse: inUse, items: items, saveDataVersion: { newVersion = $0 })
        if let newVersion { saved = newVersion }
        return report
    }

    @Test func everyRetiredItemIsAnExactPathInChargectlsOwnFolders() {
        #expect(Set(Leftovers.retired).count == Leftovers.retired.count)
        for entry in Leftovers.retired {
            #expect(AppRelease.components(entry.droppedIn) != nil, "\(entry.droppedIn) is not MAJOR.MINOR.PATCH")
            if case .file = entry.item {
                #expect(Leftovers.place(of: entry, library: "/Users/someone/Library") != nil, "\(entry.item)")
            }
        }
    }

    /// Nothing this version uses is in the list.
    @Test func theListKeepsWhatThisVersionUses() {
        let used = HelperInstall.programFiles + [HelperInstall.plistPath, HelperStartRule.path, Self.data]
        for path in used { #expect(!Leftovers.rootPaths.contains(path)) }
        for item in UninstallCleanup.libraryItems { #expect(!Leftovers.libraryItems.contains(item)) }
    }

    /// The regression: the helper's label-named copy from 0.2.0 to 0.2.4 goes after an update,
    /// the current helper, its plist and the user's settings and history stay, and a second start
    /// changes nothing.
    @Test func anUpdateFromTheOldestVersionRemovesItsLeftoversOnce() {
        let files = macFrom020()
        let before = files.paths
        var saved: String?
        let report = cleanUp(files, from: nil, inUse: [HelperInstall.programPath], saved: &saved)
        #expect(report?.removed.sorted() == [Self.legacy, Self.legacy + ".new"])
        #expect(report?.failed == [])
        #expect(saved == "0.3.13")
        #expect(files.paths == before.subtracting([Self.legacy, Self.legacy + ".new"]))

        let after = files.paths
        #expect(cleanUp(files, from: saved, saved: &saved) == nil)
        #expect(files.paths == after)
        #expect(files.removals == 2)
    }

    @Test func aRepeatedRunFindsNothingToDoAndStillSucceeds() {
        let files = macFrom020()
        var saved: String?
        _ = cleanUp(files, from: "0.2.0", saved: &saved)
        saved = nil
        let report = cleanUp(files, from: "0.2.0", saved: &saved)
        #expect(report == Leftovers.Report())
        #expect(saved == "0.3.13")
    }

    @Test func aFailedRemovalIsRetriedOnTheNextStart() {
        let files = macFrom020()
        files.failing = [Self.legacy]
        var saved: String?
        let report = cleanUp(files, from: "0.2.4", saved: &saved)
        #expect(report?.removed == [Self.legacy + ".new"])
        #expect(report?.failed.count == 1)
        #expect(saved == nil)
        #expect(files.paths.contains(Self.legacy))

        files.failing = []
        let retry = cleanUp(files, from: "0.2.4", saved: &saved)
        #expect(retry?.removed == [Self.legacy])
        #expect(saved == "0.3.13")
    }

    @Test func anUnreadableItemDoesNotStopTheRest() {
        let files = macFrom020()
        files.unreadable = [Self.legacy]
        var saved: String?
        let report = cleanUp(files, from: nil, saved: &saved)
        #expect(report?.removed == [Self.legacy + ".new"])
        #expect(report?.failed.count == 1)
        #expect(saved == nil)
    }

    @Test func missingItemsAreNotFailures() {
        let files = FakeFiles()
        var saved: String?
        #expect(cleanUp(files, from: nil, saved: &saved) == Leftovers.Report())
        #expect(saved == "0.3.13")
    }

    /// Until a restart, launchd still runs the label-named copy after moveToProgramPath.
    @Test func whatThisVersionRunsFromIsKept() {
        let files = macFrom020()
        var saved: String?
        let report = cleanUp(files, from: nil, inUse: [Self.legacy], saved: &saved)
        #expect(files.paths.contains(Self.legacy))
        #expect(report?.failed == ["\(Self.legacy): in use"])
        #expect(saved == nil)
    }

    @Test func aDowngradeOrTheSameVersion() {
        let files = macFrom020()
        var saved: String?
        #expect(cleanUp(files, from: "0.3.13", saved: &saved) == nil)
        #expect(files.paths.contains(Self.legacy))
        #expect(cleanUp(files, from: "0.4.0", saved: &saved)?.removed.count == 2)
    }

    @Test(arguments: [
        "/Library/PrivilegedHelperTools/other-helper",
        "/Library/PrivilegedHelperTools/../LaunchDaemons/com.apple.thing.plist",
        "/Library/PrivilegedHelperTools//com.tyldra.chargectl.daemon",
        "/Library/PrivilegedHelperTools",
        "/Users/someone/Documents/Chargectl",
        "/Library/Chargectl",
        "Library/PrivilegedHelperTools/com.tyldra.chargectl.daemon",
    ])
    func rootItemsOutsideChargectlsFoldersAreRefused(_ path: String) {
        let files = FakeFiles()
        files.folders(["/Library", Self.tools, "/Library/LaunchDaemons", "/Users/someone/Documents"])
        files.add([path])
        var saved: String?
        let report = cleanUp(
            files, from: nil, items: [.init(item: .file(path), owner: .root, droppedIn: "0.1.0")], saved: &saved)
        #expect(report?.removed == [])
        #expect(report?.failed.count == 1)
        #expect(files.removals == 0)
        #expect(saved == nil)
    }

    @Test(arguments: [
        "Preferences", "Application Support/Somebody Else", "/Library/Caches/Chargectl", "Caches/../../Chargectl",
    ])
    func userItemsOutsideChargectlsFoldersAreRefused(_ path: String) {
        let files = FakeFiles()
        files.folders(["/Users/someone/Library", "/Users/someone/Library/Preferences"])
        var saved: String?
        let report = cleanUp(
            files, owner: .user, from: nil, items: [.init(item: .file(path), owner: .user, droppedIn: "0.1.0")],
            saved: &saved)
        #expect(report?.failed.count == 1)
        #expect(files.removals == 0)
    }

    @Test func userItemsAndPreferenceKeysGoAndTheRestStays() {
        let files = FakeFiles()
        let library = "/Users/someone/Library"
        files.folders([library, library + "/Caches", library + "/Caches/com.tyldra.chargectl"])
        files.add([
            library + "/Caches/com.tyldra.chargectl/old.json", library + "/Caches/com.tyldra.chargectl/new.json",
        ])
        let preferences = FakePreferences(["oldKey": "1", "showInMenuBar": "1"])
        let items: [Leftovers.Retired] = [
            .init(item: .file("Caches/com.tyldra.chargectl/old.json"), owner: .user, droppedIn: "0.3.0"),
            .init(item: .preference("oldKey"), owner: .user, droppedIn: "0.3.0"),
            .init(item: .file(Self.legacy), owner: .root, droppedIn: "0.2.5"),
        ]
        var saved: String?
        let report = cleanUp(files, owner: .user, from: "0.2.9", preferences: preferences, items: items, saved: &saved)
        #expect(report?.removed == [library + "/Caches/com.tyldra.chargectl/old.json", "preference oldKey"])
        #expect(files.paths.contains(library + "/Caches/com.tyldra.chargectl/new.json"))
        #expect(preferences.values == ["showInMenuBar": "1"])
        #expect(saved == "0.3.13")
        #expect(cleanUp(files, owner: .user, from: saved, preferences: preferences, items: items, saved: &saved) == nil)
    }

    @Test func aFolderOnTheWayThatIsALinkIsNotFollowed() {
        let files = FakeFiles()
        files.folders(["/Library", "/Elsewhere"])
        files.link(Self.tools)
        files.add([Self.legacy, "/Elsewhere/com.tyldra.chargectl.daemon"])
        var saved: String?
        let report = cleanUp(files, from: nil, saved: &saved)
        #expect(files.removals == 0)
        #expect(report?.failed.count == 2)
        #expect(saved == nil)
    }

    @Test func setAsideCopiesBeyondTheNewestThreeOfEachFileGo() {
        let names = [
            "settings.json.unreadable-100", "settings.json.unreadable-500", "settings.json.unreadable-300",
            "settings.json.unreadable-200", "settings.json.unreadable-400", "state.json.unreadable-1",
            "state.json.unreadable-2", "settings.json", "history.jsonl", "notes.txt.unreadable-1",
            "settings.json.unreadable-abc", "settings.json.unreadable-", ".json.unreadable-5",
            "../settings.json.unreadable-1",
        ]
        #expect(Leftovers.setAsideToRemove(names) == ["settings.json.unreadable-100", "settings.json.unreadable-200"])
        #expect(Leftovers.setAsideToRemove(names, keep: 0).count == 7)
    }

    @Test func trimmingSetAsideCopiesKeepsTheDataFiles() {
        let files = FakeFiles()
        files.folders(["/Library", "/Library/Application Support", Self.data])
        let copies = (1...5).map { "\(Self.data)/settings.json.unreadable-\($0)" }
        files.add(copies + [Self.data + "/settings.json", Self.data + "/logs.jsonl"])
        let report = Leftovers.trimSetAside(in: Self.data, files: files)
        #expect(report.removed == Array(copies.prefix(2)))
        #expect(files.paths.contains(Self.data + "/settings.json"))
        #expect(Leftovers.trimSetAside(in: Self.data, files: files) == Leftovers.Report())
        #expect(Leftovers.trimSetAside(in: "/Missing", files: files) == Leftovers.Report())
    }

    /// On a real disk, in a temporary folder standing in for /: a link where a retired copy was
    /// is removed itself, and the file it points to stays; a linked folder is not entered.
    @Test func linksOnARealDiskAreRemovedNotFollowed() throws {
        let files = FileManager.default
        let root = files.temporaryDirectory.appendingPathComponent("LeftoversTests-\(UUID().uuidString)").path
        defer { try? files.removeItem(atPath: root) }
        let outside = root + "/outside"
        try files.createDirectory(atPath: outside, withIntermediateDirectories: true)
        try files.createDirectory(atPath: root + Self.tools, withIntermediateDirectories: true)
        try Data("keep".utf8).write(to: URL(fileURLWithPath: outside + "/target"))
        try files.createSymbolicLink(atPath: root + Self.legacy, withDestinationPath: outside + "/target")
        try files.createSymbolicLink(atPath: root + Self.legacy + ".new", withDestinationPath: outside)

        let report = Leftovers.cleanUp(
            owner: .root, dataVersion: nil, current: "0.3.13", files: SystemFiles(), preferences: nil, library: "",
            root: root, inUse: [], saveDataVersion: { _ in })
        #expect(report?.failed == [])
        #expect(report?.removed.count == 2)
        #expect(!files.fileExists(atPath: root + Self.legacy))
        #expect(try SystemFiles().kind(at: root + Self.legacy + ".new") == nil)
        #expect(files.fileExists(atPath: outside + "/target"))

        // A linked folder on the way: nothing inside it is touched.
        try files.removeItem(atPath: root + Self.tools)
        try files.createSymbolicLink(atPath: root + Self.tools, withDestinationPath: outside)
        try Data("keep".utf8).write(to: URL(fileURLWithPath: outside + "/com.tyldra.chargectl.daemon"))
        let linked = Leftovers.cleanUp(
            owner: .root, dataVersion: nil, current: "0.3.13", files: SystemFiles(), preferences: nil, library: "",
            root: root, inUse: [], saveDataVersion: { _ in })
        #expect(linked?.removed == [])
        #expect(files.fileExists(atPath: outside + "/com.tyldra.chargectl.daemon"))
    }
}

/// Paths and what they are; a folder's contents are the paths below it.
nonisolated private final class FakeFiles: LeftoverFiles {
    private(set) var entries: [String: LeftoverKind] = [:]
    var failing: Set<String> = []
    var unreadable: Set<String> = []
    private(set) var removals = 0

    var paths: Set<String> { Set(entries.keys) }

    func folders(_ paths: [String]) { for path in paths { entries[path] = .folder } }
    func add(_ paths: [String]) { for path in paths { entries[path] = .file } }
    func link(_ path: String) { entries[path] = .link }

    func kind(at path: String) throws -> LeftoverKind? {
        if unreadable.contains(path) { throw CocoaError(.fileReadNoPermission) }
        return entries[path]
    }

    func remove(_ path: String) throws {
        if failing.contains(path) { throw CocoaError(.fileWriteNoPermission) }
        guard let kind = entries.removeValue(forKey: path) else { throw CocoaError(.fileNoSuchFile) }
        if kind == .folder { entries = entries.filter { !$0.key.hasPrefix(path + "/") } }
        removals += 1
    }

    func names(in folder: String) throws -> [String] {
        entries.keys.filter { ($0 as NSString).deletingLastPathComponent == folder }
            .map { ($0 as NSString).lastPathComponent }.sorted()
    }
}

nonisolated private final class FakePreferences: LeftoverPreferences {
    private(set) var values: [String: String]

    init(_ values: [String: String]) { self.values = values }

    func contains(_ key: String) -> Bool { values[key] != nil }
    func remove(_ key: String) { values[key] = nil }
}
