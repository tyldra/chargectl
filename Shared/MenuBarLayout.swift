import Foundation

/// One thing the menu bar item can show.
nonisolated enum MenuBarPart: String, CaseIterable, Codable, Sendable, Identifiable {
    /// The charge ring, with the glyph that says what is happening.
    case ring
    /// The charge, as in "80%".
    case percent
    /// Watts from the charger, or what the Mac draws on battery.
    case power
    /// Time until the limit, full or empty.
    case time
    /// The battery's temperature.
    case temperature

    var id: Self { self }
}

/// Which parts the menu bar item shows, in what order, and how tightly. Every part is listed once;
/// at least one is on, so the item never disappears.
nonisolated struct MenuBarLayout: Equatable, Sendable {
    struct Entry: Codable, Equatable, Sendable, Identifiable {
        var part: MenuBarPart
        var isOn: Bool
        var id: MenuBarPart { part }
    }

    private(set) var entries: [Entry]
    /// Less space between the parts, and none before a unit.
    var isCompact: Bool

    init(entries: [Entry], isCompact: Bool = false) {
        self.entries = Self.normalized(entries)
        self.isCompact = isCompact
    }

    /// What versions up to 0.4.3 showed: the ring, with the percentage beside it unless it was turned off.
    static func legacy(showsPercentage: Bool) -> MenuBarLayout {
        MenuBarLayout(entries: [
            Entry(part: .ring, isOn: true), Entry(part: .percent, isOn: showsPercentage),
            Entry(part: .power, isOn: false), Entry(part: .time, isOn: false),
            Entry(part: .temperature, isOn: false),
        ])
    }

    static let standard = legacy(showsPercentage: true)

    /// The saved layout, else the one older versions' percentage switch described.
    static func load(stored: String?, legacyShowsPercentage: Bool?) -> MenuBarLayout {
        if let stored, let layout = MenuBarLayout(stored: stored) { return layout }
        return legacy(showsPercentage: legacyShowsPercentage ?? true)
    }

    var shownParts: [MenuBarPart] { entries.filter(\.isOn).map(\.part) }

    func isOn(_ part: MenuBarPart) -> Bool { shownParts.contains(part) }

    /// Off is refused for the only part that is on.
    func canTurnOff(_ part: MenuBarPart) -> Bool { shownParts != [part] }

    mutating func set(_ part: MenuBarPart, on: Bool) {
        guard let index = entries.firstIndex(where: { $0.part == part }) else { return }
        if !on, !canTurnOff(part) { return }
        entries[index].isOn = on
    }

    /// Puts part where target is now, as when one row is dropped onto another.
    mutating func move(_ part: MenuBarPart, to target: MenuBarPart) {
        guard part != target, let from = entries.firstIndex(where: { $0.part == part }),
            let to = entries.firstIndex(where: { $0.part == target })
        else { return }
        let entry = entries.remove(at: from)
        entries.insert(entry, at: to)
    }

    /// One place earlier (negative) or later (positive), for the keyboard and VoiceOver.
    mutating func move(_ part: MenuBarPart, by offset: Int) {
        guard let from = entries.firstIndex(where: { $0.part == part }) else { return }
        let to = min(max(from + offset, 0), entries.count - 1)
        guard to != from else { return }
        let entry = entries.remove(at: from)
        entries.insert(entry, at: to)
    }

    /// The parts to draw, given those with something to show now: a part without a reading, such
    /// as the time while the battery holds its charge, is left out. The ring stands in when
    /// nothing else is left, so the item never goes blank.
    func visibleParts(available: Set<MenuBarPart>) -> [MenuBarPart] {
        let parts = shownParts.filter { $0 == .ring || available.contains($0) }
        return parts.isEmpty ? [.ring] : parts
    }

    /// Every part once: saved ones in their order, then any this version adds, off. Without any
    /// part on, the ring is turned on.
    private static func normalized(_ entries: [Entry]) -> [Entry] {
        var seen = Set<MenuBarPart>()
        var result = entries.filter { seen.insert($0.part).inserted }
        for part in MenuBarPart.allCases where !seen.contains(part) {
            result.append(Entry(part: part, isOn: false))
        }
        if !result.contains(where: \.isOn), let ring = result.firstIndex(where: { $0.part == .ring }) {
            result[ring].isOn = true
        }
        return result
    }
}

nonisolated extension MenuBarLayout {
    /// What is saved in the preferences: parts a later version added and this one does not know
    /// are skipped when reading.
    private struct Stored: Codable {
        struct Entry: Codable {
            var part: String
            var isOn: Bool
        }
        var entries: [Entry]
        var isCompact: Bool
    }

    var stored: String {
        let value = Stored(
            entries: entries.map { Stored.Entry(part: $0.part.rawValue, isOn: $0.isOn) }, isCompact: isCompact)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        guard let data = try? encoder.encode(value) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }

    init?(stored: String) {
        guard let value = try? JSONDecoder().decode(Stored.self, from: Data(stored.utf8)) else { return nil }
        let entries = value.entries.compactMap { entry in
            MenuBarPart(rawValue: entry.part).map { Entry(part: $0, isOn: entry.isOn) }
        }
        self.init(entries: entries, isCompact: value.isCompact)
    }
}

/// Short forms of the numbers in the menu bar item.
nonisolated enum MenuBarText {
    static func watts(_ watts: Int, compact: Bool) -> String { compact ? "\(watts)W" : "\(watts) W" }

    /// "45m" under an hour, "1h 5m" above it ("1h5m" compact), "2h" on the hour: never read as
    /// minutes and seconds, as "0:45" could be.
    static func time(minutes: Int, compact: Bool) -> String {
        let minutes = max(0, minutes)
        let hours = minutes / 60
        let rest = minutes % 60
        if hours == 0 { return "\(rest)m" }
        if rest == 0 { return "\(hours)h" }
        return compact ? "\(hours)h\(rest)m" : "\(hours)h \(rest)m"
    }

    static func degrees(_ value: Int) -> String { "\(value)°" }
}

/// Holds a live number steady in the menu bar, which redraws the whole item on every change: a new
/// value shows only once it differs from the one shown by at least step and the shown one has
/// stayed for at least interval. A number that appears or disappears does so at once.
nonisolated struct SteadyValue: Equatable, Sendable {
    let step: Int
    let interval: TimeInterval
    private(set) var shown: Int?
    private var shownSince: Date?

    init(step: Int, interval: TimeInterval) {
        self.step = step
        self.interval = interval
    }

    mutating func update(_ value: Int?, at date: Date) -> Int? {
        guard let value else {
            shown = nil
            shownSince = nil
            return nil
        }
        if let shown, let shownSince {
            guard abs(value - shown) >= step, date.timeIntervalSince(shownSince) >= interval else { return shown }
        }
        shown = value
        shownSince = date
        return value
    }
}
