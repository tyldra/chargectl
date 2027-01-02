import AppKit
import SwiftUI

struct MenuBarLabel: View {
    let model: AppModel
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        // Reads only menuBarItem: macOS redraws the item, shadow and all, on every change, and
        // the battery readings behind it change every second.
        MenuBarItemView(item: model.menuBarItem)
            .onAppear { Dashboard.openWindow = openWindow }
    }
}

/// The parts of the menu bar item, in the order the layout gives. Also drawn by the preview in
/// Settings.
struct MenuBarItemView: View {
    let item: MenuBarItem

    var body: some View {
        // One image: a menu bar item shows one icon and one title, and drops any other text.
        Image(nsImage: MenuBarImage.image(for: item))
            .renderingMode(.template)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(item.accessibilityLabel)
    }
}

/// The whole menu bar item drawn as one template image: the ring and the numbers in the layout's
/// order, in the menu bar's font with even-width digits, so the item keeps its width as they change.
enum MenuBarImage {
    static func image(for item: MenuBarItem) -> NSImage {
        let size = NSFont.menuBarFont(ofSize: 0).pointSize
        let font = NSFont.monospacedDigitSystemFont(ofSize: size, weight: .regular)
        let attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor.black]
        let spacing: CGFloat = item.isCompact ? 3 : 5
        let ringSize: CGFloat = 16
        let height = max(ringSize, ceil(font.ascender - font.descender))
        let parts: [(width: CGFloat, text: NSAttributedString?)] = item.segments.map { segment in
            switch segment {
            case .ring: (ringSize, nil)
            case .text(_, let text):
                {
                    let string = NSAttributedString(string: text, attributes: attributes)
                    return (ceil(string.size().width), string)
                }()
            }
        }
        let width = parts.map(\.width).reduce(0, +) + spacing * CGFloat(max(parts.count - 1, 0))
        let ring = RingIcon.image(for: item, size: ringSize)
        let image = NSImage(size: NSSize(width: max(width, 1), height: height), flipped: false) { rect in
            var x: CGFloat = 0
            for part in parts {
                if let text = part.text {
                    // Centres the digits' height on the ring: draw(at:) takes the bottom of the line,
                    // the descender below the baseline.
                    text.draw(at: NSPoint(x: x, y: (rect.height - font.capHeight) / 2 + font.descender))
                } else {
                    ring.draw(in: NSRect(x: x, y: (rect.height - ringSize) / 2, width: ringSize, height: ringSize))
                }
                x += part.width + spacing
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}

/// The numbers the menu bar item shows beside the charge, held steady (SteadyValue); nil for a
/// part that is off or has nothing to show.
struct MenuBarReadings: Equatable {
    var watts: Int?
    var minutes: Int?
    var degrees: Int?
}

/// What the menu bar item shows: the ring, the charge and the parts the layout turns on.
struct MenuBarItem: Equatable {
    enum Segment: Equatable {
        case ring
        case text(MenuBarPart, String)

        var part: MenuBarPart {
            switch self {
            case .ring: .ring
            case .text(let part, _): part
            }
        }
    }

    var percent: Int?
    /// Where the ring's track ends, 0…1; nil draws the whole ring.
    var limit: Double?
    var glyph = RingIcon.Glyph.attention
    /// The helper isn't running.
    var isDashed = true
    var summary = ""
    var segments: [Segment] = [.ring]
    var isCompact = false

    init() {}

    init(model: AppModel, readings: MenuBarReadings = MenuBarReadings()) {
        percent = model.battery?.percent
        summary = model.activitySummary
        let layout = model.menuBarLayout
        isCompact = layout.isCompact
        if model.service == .running, let status = model.status {
            limit = status.settings.isEnabled ? Double(status.settings.limit) / 100 : nil
            glyph = RingIcon.glyph(for: status.activity)
            isDashed = false
        }
        // A helper that needs attention always shows the dashed ring, so the problem stays in
        // sight with the ring turned off. Not while the app is still checking, just after launch.
        let showsProblem = model.service != .running && model.service != .checking
        segments = Self.segments(layout: layout, percent: percent, readings: readings, showsProblem: showsProblem)
    }

    /// For design renders.
    init(
        percent: Int, limit: Double?, glyph: RingIcon.Glyph, layout: MenuBarLayout,
        readings: MenuBarReadings, isDashed: Bool = false
    ) {
        self.percent = percent
        self.limit = limit
        self.glyph = glyph
        self.isDashed = isDashed
        isCompact = layout.isCompact
        segments = Self.segments(layout: layout, percent: percent, readings: readings, showsProblem: isDashed)
    }

    private static func segments(
        layout: MenuBarLayout, percent: Int?, readings: MenuBarReadings, showsProblem: Bool
    ) -> [Segment] {
        let compact = layout.isCompact
        var texts: [MenuBarPart: String] = [:]
        if let percent { texts[.percent] = "\(percent)%" }
        if let watts = readings.watts { texts[.power] = MenuBarText.watts(watts, compact: compact) }
        if let minutes = readings.minutes { texts[.time] = MenuBarText.time(minutes: minutes, compact: compact) }
        if let degrees = readings.degrees { texts[.temperature] = MenuBarText.degrees(degrees) }
        var parts = layout.visibleParts(available: Set(texts.keys))
        if showsProblem, !parts.contains(.ring) { parts.insert(.ring, at: 0) }
        return parts.map { part in texts[part].map { .text(part, $0) } ?? .ring }
    }

    var accessibilityLabel: String {
        guard let percent else { return "Chargectl" }
        var words = [String(localized: "Battery \(percent) percent, \(summary)")]
        for case .text(let part, let text) in segments {
            switch part {
            case .power:
                let watts = text.filter { $0 != " " && $0 != "W" }
                words.append(String(localized: "\(watts) watts"))
            case .time: words.append(String(localized: "\(text) left"))
            case .temperature: words.append(String(localized: "\(text.filter { $0 != "°" }) degrees"))
            case .ring, .percent: break
            }
        }
        return words.joined(separator: ", ")
    }
}

/// The menu bar icon: a ring that fills clockwise from the top. Its track ends at the charge
/// limit, so a closed ring means the battery is held there, and a small glyph in the middle says
/// what is happening. Template image, so it follows the menu bar tint.
enum RingIcon {
    enum Glyph: Equatable {
        case none
        case charging
        case holding
        case discharging
        case attention
    }

    static func image(for model: AppModel, size: CGFloat = 16) -> NSImage {
        image(for: MenuBarItem(model: model), size: size)
    }

    static func image(for item: MenuBarItem, size: CGFloat = 16) -> NSImage {
        image(
            fraction: Double(item.percent ?? 0) / 100, limit: item.limit, glyph: item.glyph, dashed: item.isDashed,
            size: size)
    }

    static func glyph(for activity: ChargeActivity) -> Glyph {
        switch activity {
        case .charging, .toppingUp, .calibrating(.charging), .chargingFull: .charging
        case .holding, .holdingAbove, .full, .sailingHold, .heatPaused, .calibrating(.holding): .holding
        case .discharging, .aboveLimit, .stoppedOvercharge, .sailing, .calibrating(.draining): .discharging
        case .onBattery, .off, .starting: .none
        }
    }

    /// - Parameters:
    ///   - limit: Where the track ends, 0…1; nil draws the whole ring.
    ///   - dashed: A dotted ring, for "the helper isn't running".
    static func image(
        fraction: Double, limit: Double? = nil, glyph: Glyph = .none, dashed: Bool = false, size: CGFloat = 16
    ) -> NSImage {
        let fraction = min(max(fraction, 0), 1)
        let image = NSImage(size: NSSize(width: size, height: size), flipped: true) { rect in
            let unit = rect.width / 16
            let center = NSPoint(x: rect.midX, y: rect.midY)
            let radius = 6.15 * unit
            let lineWidth = 1.9 * unit

            func arc(to end: Double) -> NSBezierPath {
                let path = NSBezierPath()
                // Flipped: angles run clockwise on screen.
                path.appendArc(
                    withCenter: center, radius: radius, startAngle: -90, endAngle: -90 + 360 * min(end, 0.9999),
                    clockwise: false)
                path.lineWidth = lineWidth
                path.lineCapStyle = .round
                return path
            }

            if dashed {
                let track = NSBezierPath(
                    ovalIn: NSRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                track.lineWidth = lineWidth
                track.setLineDash([1.6 * unit, 2.1 * unit], count: 2, phase: 0)
                NSColor.black.withAlphaComponent(0.45).setStroke()
                track.stroke()
            } else {
                NSColor.black.withAlphaComponent(0.32).setStroke()
                arc(to: max(limit ?? 1, fraction)).stroke()
                if fraction > 0 {
                    NSColor.black.setStroke()
                    arc(to: fraction).stroke()
                }
            }

            NSColor.black.setFill()
            NSColor.black.setStroke()
            func p(_ x: Double, _ y: Double) -> NSPoint { NSPoint(x: x * unit, y: y * unit) }
            switch glyph {
            case .none:
                break
            case .charging:
                let bolt = NSBezierPath()
                bolt.move(to: p(8.75, 4.4))
                bolt.line(to: p(5.7, 8.75))
                bolt.line(to: p(7.9, 8.75))
                bolt.line(to: p(7.25, 11.6))
                bolt.line(to: p(10.3, 7.25))
                bolt.line(to: p(8.1, 7.25))
                bolt.close()
                bolt.fill()
            case .holding:
                NSBezierPath(
                    roundedRect: NSRect(origin: p(6.15, 5.9), size: NSSize(width: 1.3 * unit, height: 4.2 * unit)),
                    xRadius: 0.5 * unit, yRadius: 0.5 * unit
                ).fill()
                NSBezierPath(
                    roundedRect: NSRect(origin: p(8.55, 5.9), size: NSSize(width: 1.3 * unit, height: 4.2 * unit)),
                    xRadius: 0.5 * unit, yRadius: 0.5 * unit
                ).fill()
            case .discharging:
                let arrow = NSBezierPath()
                arrow.move(to: p(8, 5.4))
                arrow.line(to: p(8, 10.3))
                arrow.move(to: p(6.1, 8.5))
                arrow.line(to: p(8, 10.4))
                arrow.line(to: p(9.9, 8.5))
                arrow.lineWidth = 1.3 * unit
                arrow.lineCapStyle = .round
                arrow.lineJoinStyle = .round
                arrow.stroke()
            case .attention:
                NSBezierPath(
                    roundedRect: NSRect(origin: p(7.35, 4.9), size: NSSize(width: 1.3 * unit, height: 4 * unit)),
                    xRadius: 0.55 * unit, yRadius: 0.55 * unit
                ).fill()
                NSBezierPath(ovalIn: NSRect(origin: p(7.2, 9.9), size: NSSize(width: 1.6 * unit, height: 1.6 * unit)))
                    .fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
