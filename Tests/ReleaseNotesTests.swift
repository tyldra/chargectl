import Foundation
import Testing

@Suite struct ReleaseNotesTests {
    private static let changelog = """
        # Changelog

        ## [Unreleased]

        ### Added

        - Not out yet.

        ## [1.1.0] - 2026-12-20

        **Two things at once.** And `more`.

        ### Action needed

        Install the helper again in [Settings](https://example.com).

        ### Added

        - **Pick what shows.** In Settings › Menu bar, turn parts on
          and off. ([#1](https://example.com/1), reported by @someone in #2)
          - A detail of it.
        - **Settings › Updates** has it.

        ### Fixed

        - Version 0.5.1 no longer hides `28m` or the icon. It did before. ([#3](https://example.com/3))

        ## [1.0.1] - 2026-12-10

        **The Dock icon goes too.**

        ### Action needed

        None. This release needs no changes from you.

        ### Fixed

        - Uninstalling also removes the Dock icon. ([#4](https://example.com/4))

        [Unreleased]: https://example.com
        [1.1.0]: https://example.com
        """

    @Test func readsOneVersionAsPlainLines() throws {
        let notes = try #require(ReleaseNotes(changelog: Self.changelog, version: "1.1.0"))
        #expect(notes.summary == "Two things at once. And more.")
        #expect(notes.action == "Install the helper again in Settings.")
        #expect(
            notes.changes == [
                "Pick what shows.", "Settings › Updates has it.", "Version 0.5.1 no longer hides 28m or the icon.",
            ])
    }

    @Test func aSummaryOfOneChangeIsNotRepeated() throws {
        let notes = try #require(ReleaseNotes(changelog: Self.changelog, version: "1.0.1"))
        #expect(notes.summary == "The Dock icon goes too.")
        #expect(notes.action == nil)
        #expect(notes.changes.isEmpty)
    }

    @Test func highlightsStandForTheWholeRelease() throws {
        let changelog =
            "## [2.0.0]\n\n### Highlights\n\n- **Widgets.** Eight.\n- **Full by.** In time.\n\n### Added\n\n- More."
        let notes = try #require(ReleaseNotes(changelog: changelog, version: "2.0.0"))
        #expect(notes.changes == ["Widgets.", "Full by."])
    }

    @Test func aVersionWithoutASectionHasNoNotes() {
        #expect(ReleaseNotes(changelog: Self.changelog, version: "1.1") == nil)
        #expect(ReleaseNotes(changelog: "", version: "1.1.0") == nil)
    }

    /// Every released section gives a prompt something to say, without leftover Markdown.
    @Test func everyReleaseOfChargectlCanBeShown() throws {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("CHANGELOG.md")
        let changelog = try String(contentsOf: file, encoding: .utf8)
        let versions = changelog.matches(of: /(?m)^## \[(\d+\.\d+\.\d+)\]/).map { String($0.output.1) }
        #expect(versions.count > 10)
        for version in versions {
            let notes = try #require(ReleaseNotes(changelog: changelog, version: version))
            let lines = notes.changes + [notes.summary, notes.action].compactMap(\.self)
            #expect(!lines.isEmpty, "\(version) says nothing")
            for line in lines {
                #expect(!line.isEmpty && line.count <= 400, "\(version): \(line)")
                #expect(!line.contains("](") && !line.contains("**") && !line.contains("`"), "\(version): \(line)")
            }
        }
    }
}
