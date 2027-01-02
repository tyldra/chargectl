import AppKit
import SwiftUI

/// A new version, in the middle of the dashboard on every page: what it brings, with Restart to
/// Update, Later and Skip This Version. Later puts it away for this version, which then installs once
/// the window is closed; Skip This Version stops offering it until a newer one comes or you check for
/// updates in Settings. The same prompt shows the download and says when an install from it failed.
struct UpdatePrompt: View {
    private let updater = Updater.shared

    var body: some View {
        PromptOverlay(id: updater.promptVersion) { version in
            switch updater.phase {
            case .downloading(_, let percent): downloading(version, percent)
            case .installing: installing(version)
            case .failed: failed(version, updater.failure?.reason)
            default: offer(version)
            }
        }
    }

    @ViewBuilder private func offer(_ version: String) -> some View {
        PromptHeader(title: "Chargectl \(version) is available", detail: "You have \(DaemonIdentity.version).")
        if let notes = updater.notes {
            NotesList(notes: notes, limit: 3).padding(.top, 16)
        } else {
            Text(
                "Chargectl restarts into the new version. It’s downloaded from GitHub and checked against its signed checksum and code signature first. Later installs it when you close this window."
            )
            .font(.system(size: 12.5))
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 14)
        }
        AllNotesButton(version: version).padding(.top, 10)
        HStack(spacing: 8) {
            Button("Skip This Version") { updater.skip() }
                .buttonStyle(SoftButtonStyle())
            Spacer(minLength: 12)
            later
            Button {
                Task { await updater.installAvailable() }
            } label: {
                Label("Restart to Update", systemImage: "arrow.down.to.line")
            }
            .buttonStyle(SoftButtonStyle(kind: .primary))
            .keyboardShortcut(.defaultAction)
        }
        .padding(.top, 18)
    }

    @ViewBuilder private func downloading(_ version: String, _ percent: Int?) -> some View {
        PromptHeader(title: "Updating Chargectl", detail: "Version \(version)")
        UpdateProgress(percent: percent).padding(.top, 20)
        Group {
            if let percent {
                Text("Downloading, \(percent)%. Chargectl restarts when it’s done.")
            } else {
                Text("Downloading… Chargectl restarts when it’s done.")
            }
        }
        .font(.system(size: 12).monospacedDigit())
        .foregroundStyle(.secondary)
        .padding(.top, 10)
        HStack {
            Spacer()
            Button("Cancel") { updater.cancelDownload() }
                .buttonStyle(SoftButtonStyle())
                .keyboardShortcut(.cancelAction)
        }
        .padding(.top, 18)
    }

    @ViewBuilder private func installing(_ version: String) -> some View {
        PromptHeader(title: "Updating Chargectl", detail: "Version \(version)")
        UpdateProgress(percent: nil).padding(.top, 20)
        Text("Installing \(version)…").font(.system(size: 12)).foregroundStyle(.secondary).padding(.top, 10)
    }

    @ViewBuilder private func failed(_ version: String, _ reason: String?) -> some View {
        PromptHeader(
            title: "The update to \(version) failed",
            detail: "Nothing was changed. You are still on \(DaemonIdentity.version).", isWarning: true)
        if let reason {
            Text(reason)
                .font(.system(size: 12.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 14)
        }
        HStack(spacing: 8) {
            Button("Skip This Version") { updater.skip() }
                .buttonStyle(SoftButtonStyle())
            Spacer(minLength: 12)
            later
            Button {
                Task { await updater.installAvailable() }
            } label: {
                Label("Try Again", systemImage: "arrow.clockwise")
            }
            .buttonStyle(SoftButtonStyle(kind: .primary))
            .keyboardShortcut(.defaultAction)
        }
        .padding(.top, 18)
    }

    private var later: some View {
        Button("Later") { updater.postpone() }
            .buttonStyle(SoftButtonStyle())
            .keyboardShortcut(.cancelAction)
    }
}

/// What this version brings, the first time the dashboard opens after an update, made like the update
/// prompt.
struct WhatsNewPrompt: View {
    private let updater = Updater.shared

    var body: some View {
        PromptOverlay(id: updater.promptVersion == nil ? updater.updated?.from : nil) { from in
            PromptHeader(title: "What’s New in Chargectl \(DaemonIdentity.version)", detail: "Updated from \(from)")
            if let notes = updater.updated?.notes { NotesList(notes: notes, limit: 6).padding(.top, 16) }
            AllNotesButton(version: DaemonIdentity.version).padding(.top, 10)
            HStack {
                Spacer()
                Button("Done") { updater.dismissUpdated() }
                    .buttonStyle(SoftButtonStyle(kind: .primary))
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 18)
            // Escape puts it away too.
            .background {
                Button("") { updater.dismissUpdated() }
                    .keyboardShortcut(.cancelAction)
                    .opacity(0)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// The card both prompts are on, over the dimmed dashboard. Shown while there is an `id`.
private struct PromptOverlay<Content: View>: View {
    let id: String?
    @ViewBuilder let content: (String) -> Content
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let id {
                Color.black.opacity(scheme == .dark ? 0.42 : 0.2)
                    .contentShape(Rectangle())
                    .transition(.opacity)
                card(id)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .animation(.easeOut(duration: 0.2), value: id)
    }

    private func card(_ id: String) -> some View {
        VStack(alignment: .leading, spacing: 0) { content(id) }
            .padding(20)
            .frame(width: 440, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
                shape.fill(Theme.window)
                shape.fill(
                    LinearGradient(colors: [Theme.cardTop, Theme.cardBottom], startPoint: .top, endPoint: .bottom))
            }
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.lineStrong))
            .shadow(color: .black.opacity(scheme == .dark ? 0.45 : 0.18), radius: 32, y: 14)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
    }
}

private struct PromptHeader: View {
    let title: LocalizedStringKey
    let detail: LocalizedStringKey
    var isWarning = false

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if isWarning {
                    Image(systemName: "exclamationmark.triangle")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(Theme.warn)
                        .frame(width: 40, height: 40)
                        .background(Theme.warnSoft, in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                } else {
                    Image(nsImage: NSApplication.shared.applicationIconImage).resizable().frame(width: 48, height: 48)
                        .padding(-4)
                }
            }
            .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.system(size: 15, weight: .semibold)).accessibilityAddTraits(.isHeader)
                Text(detail).font(.system(size: 12)).foregroundStyle(.secondary)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A release's lines. They come from the changelog, which is in English.
private struct NotesList: View {
    let notes: ReleaseNotes
    let limit: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let action = notes.action {
                Label(action, systemImage: "exclamationmark.triangle")
                    .labelStyle(TintedIconLabelStyle(tint: Theme.warn))
            }
            if let summary = notes.summary { Text(summary).fontWeight(.medium) }
            ForEach(notes.changes.prefix(limit), id: \.self) { change in
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Circle().fill(Theme.accent).frame(width: 5, height: 5).alignmentGuide(.firstTextBaseline) {
                        $0[.bottom] + 2
                    }
                    Text(change)
                }
            }
        }
        .font(.system(size: 12.5))
        .fixedSize(horizontal: false, vertical: true)
        .environment(\.locale, Locale(identifier: "en"))
    }
}

private struct AllNotesButton: View {
    let version: String

    var body: some View {
        if let page = AppRelease.notes(version) {
            Button("All release notes") { NSWorkspace.shared.open(page) }
                .buttonStyle(.plain)
                .font(.system(size: 12.5))
                .foregroundStyle(Theme.accent)
                .pointerStyle(.link)
        }
    }
}

/// How far an update is, as the charge bar draws a level. Without a percent a short piece runs along it.
struct UpdateProgress: View {
    let percent: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { space in
            Capsule().fill(Theme.track)
            if let percent {
                fill.frame(width: max(8, space.size.width * Double(percent) / 100))
                    .animation(reduceMotion ? nil : .linear(duration: 0.15), value: percent)
            } else if reduceMotion {
                fill.opacity(0.45)
            } else {
                TimelineView(.animation) { time in
                    let turn = time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.6) / 1.6
                    fill.frame(width: space.size.width * 0.3)
                        .offset(x: space.size.width * (turn * 1.3 - 0.3))
                }
            }
        }
        .frame(height: 8)
        .clipShape(Capsule())
        .accessibilityElement()
        .accessibilityLabel("Update progress")
        .accessibilityValue(percent.map { Text(verbatim: "\($0)%") } ?? Text(verbatim: ""))
    }

    private var fill: some View { Capsule().fill(Theme.accent) }
}
