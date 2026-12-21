import Foundation
import Testing

@Suite struct MenuBarLayoutTests {
    @Test func keepsWhatOlderVersionsShowed() {
        #expect(MenuBarLayout.load(stored: nil, legacyShowsPercentage: nil).shownParts == [.ring, .percent])
        #expect(MenuBarLayout.load(stored: nil, legacyShowsPercentage: false).shownParts == [.ring])
        #expect(MenuBarLayout.load(stored: "not json", legacyShowsPercentage: false).shownParts == [.ring])
    }

    @Test func savesAndReadsBack() {
        var layout = MenuBarLayout.standard
        layout.set(.power, on: true)
        layout.move(.power, to: .ring)
        layout.isCompact = true
        let read = MenuBarLayout(stored: layout.stored)
        #expect(read == layout)
        #expect(read?.shownParts == [.power, .ring, .percent])
        #expect(MenuBarLayout.load(stored: layout.stored, legacyShowsPercentage: false) == layout)
    }

    /// A layout saved by a later version can name parts this one doesn't know, and miss parts it
    /// added; each part is listed once.
    @Test func readsLayoutsFromOtherVersions() throws {
        let stored = """
            {"entries":[{"isOn":true,"part":"time"},{"isOn":true,"part":"altitude"},\
            {"isOn":false,"part":"time"},{"isOn":true,"part":"percent"}],"isCompact":false}
            """
        let layout = try #require(MenuBarLayout(stored: stored))
        #expect(layout.entries.map(\.part) == [.time, .percent, .ring, .power, .temperature])
        #expect(layout.shownParts == [.time, .percent])
    }

    @Test func oneOfThePartsStaysOn() {
        var layout = MenuBarLayout.legacy(showsPercentage: false)
        #expect(!layout.canTurnOff(.ring))
        layout.set(.ring, on: false)
        #expect(layout.shownParts == [.ring])
        layout.set(.time, on: true)
        layout.set(.ring, on: false)
        #expect(layout.shownParts == [.time])
        let empty = MenuBarLayout(entries: MenuBarPart.allCases.map { .init(part: $0, isOn: false) })
        #expect(empty.shownParts == [.ring])
    }

    @Test func movesByDragAndByKeyboard() {
        var layout = MenuBarLayout.standard
        layout.move(.temperature, to: .percent)
        #expect(layout.entries.map(\.part) == [.ring, .temperature, .percent, .power, .time])
        layout.move(.ring, to: .time)
        #expect(layout.entries.map(\.part) == [.temperature, .percent, .power, .time, .ring])
        layout.move(.ring, by: -1)
        #expect(layout.entries.map(\.part) == [.temperature, .percent, .power, .ring, .time])
        layout.move(.temperature, by: -1)
        #expect(layout.entries.first?.part == .temperature)
        layout.move(.time, by: 5)
        #expect(layout.entries.last?.part == .time)
    }

    /// The time has nothing to show while the battery holds its charge; the item never goes blank.
    @Test func leavesOutPartsWithNothingToShow() {
        var layout = MenuBarLayout.legacy(showsPercentage: false)
        layout.set(.time, on: true)
        layout.set(.ring, on: false)
        #expect(layout.visibleParts(available: [.time]) == [.time])
        #expect(layout.visibleParts(available: []) == [.ring])
        layout.set(.power, on: true)
        #expect(layout.visibleParts(available: [.power, .percent]) == [.power])
    }

    @Test func writesShortNumbers() {
        #expect(MenuBarText.watts(19, compact: false) == "19 W")
        #expect(MenuBarText.watts(19, compact: true) == "19W")
        #expect(MenuBarText.time(minutes: 28, compact: false) == "28m")
        #expect(MenuBarText.time(minutes: 80, compact: false) == "1h 20m")
        #expect(MenuBarText.time(minutes: 80, compact: true) == "1h20m")
        #expect(MenuBarText.time(minutes: 120, compact: false) == "2h")
        #expect(MenuBarText.time(minutes: 0, compact: false) == "0m")
        #expect(MenuBarText.degrees(31) == "31°")
    }

    /// Watts change every second; the menu bar redraws only when the shown number changes.
    @Test func holdsLiveNumbersSteady() {
        let start = Date(timeIntervalSince1970: 1_000)
        var watts = SteadyValue(step: 1, interval: 10)
        #expect(watts.update(19, at: start) == 19)
        #expect(watts.update(21, at: start.addingTimeInterval(3)) == 19)
        #expect(watts.update(20, at: start.addingTimeInterval(11)) == 20)
        #expect(watts.update(20, at: start.addingTimeInterval(30)) == 20)
        #expect(watts.update(nil, at: start.addingTimeInterval(31)) == nil)
        #expect(watts.update(60, at: start.addingTimeInterval(32)) == 60)
        var steadier = SteadyValue(step: 2, interval: 0)
        #expect(steadier.update(10, at: start) == 10)
        #expect(steadier.update(11, at: start) == 10)
        #expect(steadier.update(12, at: start) == 12)
    }
}
