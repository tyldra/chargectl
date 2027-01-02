import Foundation

/// What a version brings, in the few plain lines a prompt has room for, taken from that version's
/// section in CHANGELOG.md. The app carries the file for the version it is, and reads the copy at a
/// newer version's tag to say what that one brings.
nonisolated struct ReleaseNotes: Equatable, Sendable {
    var version: String
    /// The sentence in bold at the top of the section.
    var summary: String?
    /// What the person has to do. nil when the section says there is nothing.
    var action: String?
    /// The first sentence of each entry, in the section's order.
    var changes: [String]

    private static let longest = 200
    /// What the person has to do is not cut short so soon.
    private static let longestAction = 400

    /// nil when the changelog has no section for the version.
    init?(changelog: String, version: String) {
        var heading = ""
        var found = false
        var blocks: [Block] = []
        /// Whether the next line goes on with the last block.
        var open = false
        for line in changelog.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("## ") {
                if found { break }
                found = line.hasPrefix("## [\(version)]")
                continue
            }
            guard found else { continue }
            let text = line.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("### ") {
                heading = String(text.dropFirst(4))
                open = false
            } else if text.isEmpty || text.wholeMatch(of: /\[[^\]]+\]: .*/) != nil {
                open = false
            } else if text.hasPrefix("- ") {
                blocks.append(
                    Block(
                        heading: heading, kind: line.hasPrefix("- ") ? .entry : .detail, text: String(text.dropFirst(2))
                    ))
                open = true
            } else if open {
                blocks[blocks.count - 1].text += " " + text
            } else {
                blocks.append(Block(heading: heading, kind: .paragraph, text: text))
                open = true
            }
        }
        guard found else { return nil }
        self.version = version
        summary = blocks.first { $0.heading.isEmpty && $0.kind == .paragraph }.map { Self.plain($0.text) }
        let action = blocks.first { $0.heading == "Action needed" }.map { Self.plain($0.text, Self.longestAction) }
        self.action = action.flatMap { $0.hasPrefix("None") ? nil : $0 }
        let entries = blocks.filter { $0.kind == .entry && $0.heading != "Action needed" }
        // A large release picks its own highlights.
        let highlights = entries.filter { $0.heading == "Highlights" }
        changes = (highlights.isEmpty ? entries : highlights).map { Self.firstSentence($0.text) }
        // The summary of a release with one change says that change already.
        if summary != nil, changes.count == 1 { changes = [] }
    }

    private struct Block {
        enum Kind { case paragraph, entry, detail }
        var heading: String
        var kind: Kind
        var text: String
    }

    private static func firstSentence(_ text: String) -> String {
        if let bold = text.prefixMatch(of: /\*\*([^*]+[.!?])\*\*/) { return plain(String(bold.output.1)) }
        let text = plain(text)
        guard let end = text.firstMatch(of: /[.!?](?=\s+\p{Lu})/) else { return text }
        return String(text[..<end.range.upperBound])
    }

    /// Without Markdown, the pull request links at the end and the credits after them.
    private static func plain(_ text: String, _ most: Int = longest) -> String {
        let text = text.replacing(/<!--.*?-->/, with: "")
            .replacing(/\s*\(\[#\d+\]\(.*$/, with: "")
            .replacing(/\[([^\]]+)\]\([^)]*\)/) { String($0.output.1) }
            .replacing("**", with: "").replacing("`", with: "")
            .trimmingCharacters(in: .whitespaces)
        return text.count <= most ? text : text.prefix(most - 1) + "…"
    }
}
