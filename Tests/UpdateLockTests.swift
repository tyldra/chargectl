import Foundation
import Testing

@Suite struct UpdateLockTests {
    let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)

    @Test func letsOneHolderAtATime() throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder) }
        let path = folder.appendingPathComponent("update.lock").path
        var first = try UpdateLock.take(at: path)
        #expect(first != nil)
        #expect(try UpdateLock.take(at: path) == nil)
        first = nil
        #expect(try UpdateLock.take(at: path) != nil)
    }

    @Test func failsWhenTheFileCannotBeOpened() {
        let path = folder.appendingPathComponent("missing/update.lock").path
        #expect(throws: POSIXError.self) { try UpdateLock.take(at: path) }
    }
}
