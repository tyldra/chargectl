import Foundation
import os

/// JSON files under /Library/Application Support/Chargectl, owned by root.
///
/// Settings and state are small and saved whole. History and logs grow by one entry at a time, so
/// they are kept one JSON object per line: recording an entry appends a line instead of rewriting
/// the file.
struct Store {
    enum File: String {
        case settings
        case state
        case history
        case logs
        case macOSLimit
        case daily
        /// Present while Chargectl is quit and macOS manages charging.
        case handedBack
        /// Stretches off the charger, for the smart limit (UnplugSession).
        case sessions
        /// When the charger was unplugged, while it is.
        case unplugged
        /// The version whose cleanup of older versions' files last finished (Leftovers).
        case dataVersion
    }

    static let system = Store(
        directory: URL(fileURLWithPath: "/Library/Application Support/Chargectl", isDirectory: true))

    let directory: URL
    private let logger = Logger(subsystem: "com.tyldra.chargectl", category: "store")

    /// What reading a file found. A file that is there but cannot be read is not the same as no
    /// file: only a missing one means nothing was saved yet.
    enum Loaded<Value> {
        case missing
        case value(Value)
        /// The reason, for the log. A file that could not be decoded is moved aside, and the
        /// next save starts a new one.
        case unreadable(String, movedAside: Bool)

        var value: Value? {
            if case .value(let value) = self { return value }
            return nil
        }
    }

    init(directory: URL) {
        self.directory = directory
    }

    /// The saved value, or nil when there is none or it cannot be read. Use read(_:from:) where
    /// the two must be told apart.
    func load<Value: Decodable>(_ type: Value.Type, from file: File) -> Value? {
        read(type, from: file).value
    }

    /// Reads a saved value. A file that cannot be decoded is renamed with an `unreadable` suffix,
    /// so the next save does not overwrite what it held.
    func read<Value: Decodable>(_ type: Value.Type, from file: File) -> Loaded<Value> {
        let url = url(for: file)
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            return .missing
        } catch {
            logger.error("could not read \(url.path, privacy: .public): \(error, privacy: .public)")
            return .unreadable(
                "\(file.rawValue).json could not be read: \(error.localizedDescription)", movedAside: false)
        }
        do {
            return .value(try Coding.decode(type, from: data))
        } catch {
            let aside = url.appendingPathExtension("unreadable-\(Int(Date.now.timeIntervalSince1970))")
            do {
                try FileManager.default.moveItem(at: url, to: aside)
            } catch let moveError {
                logger.error(
                    "could not move \(url.path, privacy: .public) aside: \(moveError, privacy: .public)")
                return .unreadable("\(file.rawValue).json is damaged and could not be moved aside", movedAside: false)
            }
            logger.error("moved unreadable \(url.path, privacy: .public) aside: \(error, privacy: .public)")
            return .unreadable("\(file.rawValue).json is damaged; kept as \(aside.lastPathComponent)", movedAside: true)
        }
    }

    func save<Value: Encodable>(_ value: Value, to file: File) {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try Coding.encode(value).write(to: url(for: file), options: .atomic)
        } catch {
            logger.error("could not save \(file.rawValue, privacy: .public): \(error, privacy: .public)")
        }
    }

    func remove(_ file: File) {
        try? FileManager.default.removeItem(at: url(for: file))
    }

    func removeAll() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    // MARK: Lines

    /// Every entry of a line file, oldest first. Versions before 0.1.11 kept the list as one JSON
    /// array; those entries come first. A line cut short by a crash is skipped.
    func loadLines<Value: Decodable>(_ type: Value.Type, from file: File) -> [Value] {
        var values = load([Value].self, from: file) ?? []
        guard let data = try? Data(contentsOf: linesURL(for: file)) else { return values }
        for line in data.split(separator: UInt8(ascii: "\n")) {
            if let value = try? Coding.decode(type, from: Data(line)) { values.append(value) }
        }
        return values
    }

    /// Adds one entry to the end of a line file.
    func append<Value: Encodable>(_ value: Value, to file: File) {
        let url = linesURL(for: file)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            if !FileManager.default.fileExists(atPath: url.path) {
                guard FileManager.default.createFile(atPath: url.path, contents: nil) else {
                    throw CocoaError(.fileWriteUnknown)
                }
            }
            let handle = try FileHandle(forUpdating: url)
            defer { try? handle.close() }
            var line = Coding.encode(value) + Data("\n".utf8)
            // A line cut short by a crash has no newline; ending it keeps this entry on a line of
            // its own, so loadLines skips only the broken one.
            let end = try handle.seekToEnd()
            if end > 0 {
                try handle.seek(toOffset: end - 1)
                if try handle.read(upToCount: 1) != Data("\n".utf8) { line.insert(UInt8(ascii: "\n"), at: 0) }
                try handle.seekToEnd()
            }
            try handle.write(contentsOf: line)
        } catch {
            logger.error("could not append to \(file.rawValue, privacy: .public): \(error, privacy: .public)")
        }
    }

    /// Writes a line file from scratch, dropping entries that were trimmed and any line cut short,
    /// and moves an old JSON array file over to lines.
    func replaceLines<Value: Encodable>(_ values: [Value], in file: File) {
        var data = Data()
        for value in values { data += Coding.encode(value) + Data("\n".utf8) }
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try data.write(to: linesURL(for: file), options: .atomic)
            remove(file)
        } catch {
            logger.error("could not rewrite \(file.rawValue, privacy: .public): \(error, privacy: .public)")
        }
    }

    private func url(for file: File) -> URL {
        directory.appendingPathComponent("\(file.rawValue).json")
    }

    private func linesURL(for file: File) -> URL {
        directory.appendingPathComponent("\(file.rawValue).jsonl")
    }
}
