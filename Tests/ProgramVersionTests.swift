import Foundation
import Testing

@Suite struct ProgramVersionTests {
    /// The helper reads the version linked into a program, its own and the one in the app, to
    /// notice an update made while it was stopped.
    @Test func readsNothingFromAFileThatIsNoProgram() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("not-a-program-\(UUID())")
        try Data("plain text".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: file) }
        #expect(ChargeController.programVersion(file.path) == nil)
        #expect(ChargeController.programVersion("/nonexistent/Chargectl Service") == nil)
    }
}
