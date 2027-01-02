import SwiftUI
import UniformTypeIdentifiers

extension MenuBarPart {
    var title: String {
        switch self {
        case .ring: String(localized: "Charge ring")
        case .percent: String(localized: "Percentage")
        case .power: String(localized: "Power")
        case .time: String(localized: "Time left")
        case .temperature: String(localized: "Temperature")
        }
    }

    var detail: String {
        switch self {
        case .ring: String(localized: "Fills to the charge; a glyph says what is happening.")
        case .percent: String(localized: "The charge.")
        case .power: String(localized: "Charger watts, or what the Mac uses on battery.")
        case .time: String(localized: "Until the limit, full or empty; hidden while holding.")
        case .temperature: String(localized: "The battery’s, in your temperature unit.")
        }
    }

    var symbol: String {
        switch self {
        case .ring: "circle.circle"
        case .percent: "percent"
        case .power: "bolt"
        case .time: "clock"
        case .temperature: "thermometer.medium"
        }
    }
}

/// The parts of the menu bar item as rows: a switch for each, dragged into order. The item and
/// the preview above change as the rows do.
struct MenuBarPartsEditor: View {
    let model: AppModel
    @State private var dragging: MenuBarPart?

    var body: some View {
        let layout = model.menuBarLayout
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text("What it shows").font(.system(size: 13, weight: .medium))
                Text("Turn parts on, and drag them into the order you want.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            VStack(spacing: 0) {
                ForEach(Array(layout.entries.enumerated()), id: \.element.id) { index, entry in
                    PartRow(
                        part: entry.part, isOn: entry.isOn, sample: sample(entry.part),
                        canTurnOff: layout.canTurnOff(entry.part), isFirst: index == 0,
                        isLast: index == layout.entries.count - 1, isDragged: dragging == entry.part,
                        set: { on in
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) {
                                model.menuBarLayout.set(entry.part, on: on)
                            }
                            Confirmations.shared.show(
                                on
                                    ? String(localized: "\(entry.part.title) shown")
                                    : String(localized: "\(entry.part.title) hidden"))
                        },
                        move: { offset in
                            withAnimation(.snappy(duration: 0.25)) { model.menuBarLayout.move(entry.part, by: offset) }
                        }
                    )
                    .onDrag {
                        dragging = entry.part
                        return NSItemProvider(object: entry.part.rawValue as NSString)
                    }
                    .onDrop(
                        of: [.text],
                        delegate: PartDrop(target: entry.part, dragging: $dragging) { part, target in
                            withAnimation(.snappy(duration: 0.25)) { model.menuBarLayout.move(part, to: target) }
                        })
                }
            }
            .background(Theme.hover, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Theme.line))
        }
        .padding(.vertical, 13)
        .padding(.leading, 16)
        .overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
        .overlay(alignment: .topLeading) {
            // The same elbow as the other rows under Show in menu bar (SettingRow).
            Elbow().stroke(Theme.lineStrong, style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                .frame(width: 10, height: 21)
                .offset(x: 2, y: 1)
        }
    }

    /// What the part would show now, as on the item, or a dash when it has nothing to show.
    private func sample(_ part: MenuBarPart) -> String {
        let compact = model.menuBarLayout.isCompact
        switch part {
        case .ring: return ""
        case .percent: return model.battery.map { "\($0.percent)%" } ?? "–"
        case .power: return model.menuBarWatts.map { MenuBarText.watts(Int($0.rounded()), compact: compact) } ?? "–"
        case .time: return model.estimate?.minutes.map { MenuBarText.time(minutes: $0, compact: compact) } ?? "–"
        case .temperature:
            let unit =
                UserDefaults.standard.string(forKey: PreferenceKey.temperatureUnit).flatMap(TemperatureUnit.init)
                ?? .systemDefault
            return model.battery?.temperature.map { MenuBarText.degrees(Int(unit.value($0).rounded())) } ?? "–"
        }
    }
}

private struct PartRow: View {
    let part: MenuBarPart
    let isOn: Bool
    let sample: String
    let canTurnOff: Bool
    let isFirst: Bool
    let isLast: Bool
    let isDragged: Bool
    let set: @MainActor @Sendable (Bool) -> Void
    let move: @MainActor @Sendable (Int) -> Void
    @State private var isHovered = false

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "line.3.horizontal")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.tertiary)
                .opacity(isHovered || isDragged ? 1 : 0.55)
                .frame(width: 14)
            Image(systemName: part.symbol)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(isOn ? Theme.accent : Color.secondary)
                .frame(width: 18)
            VStack(alignment: .leading, spacing: 1) {
                Text(part.title).font(.system(size: 13, weight: .medium))
                Text(part.detail).font(.system(size: 11.5)).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Group {
                if part == .ring {
                    Image(systemName: "circle.dashed").opacity(0)
                } else {
                    Text(sample)
                }
            }
            .font(.system(size: 12, weight: .medium))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .frame(minWidth: 44, alignment: .trailing)
            Toggle("", isOn: Binding(get: { isOn }, set: set))
                .toggleStyle(GlowSwitchStyle())
                .labelsHidden()
                .disabled(isOn && !canTurnOff)
                .help(isOn && !canTurnOff ? "One part always stays on." : "")
                .accessibilityLabel("Show \(part.title)")
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
        .background(isDragged ? Theme.accentSoft : isHovered ? Theme.hover : .clear)
        .overlay(alignment: .top) { if !isFirst { Rectangle().fill(Theme.line).frame(height: 1) } }
        .opacity(isDragged ? 0.6 : 1)
        .onHover { isHovered = $0 }
        .contextMenu {
            Button("Move Up") { move(-1) }.disabled(isFirst)
            Button("Move Down") { move(1) }.disabled(isLast)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(named: "Move Up") { move(-1) }
        .accessibilityAction(named: "Move Down") { move(1) }
    }
}

/// Moves the dragged part into the place of the row it passes over, so the rows reorder as the
/// pointer moves.
private struct PartDrop: DropDelegate {
    let target: MenuBarPart
    @Binding var dragging: MenuBarPart?
    let move: (MenuBarPart, MenuBarPart) -> Void

    func dropEntered(info: DropInfo) {
        guard let dragging, dragging != target else { return }
        move(dragging, target)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? { DropProposal(operation: .move) }

    func performDrop(info: DropInfo) -> Bool {
        dragging = nil
        return true
    }
}
