import AppKit
import SwiftUI

/// A new version, in the middle of the dashboard on every page, with Restart to Update, Later and
/// Skip This Version. Later puts it away for this version, which then installs once the window is
/// closed; Skip This Version stops offering it until a newer one comes or you check for updates in
/// Settings. The prompt also says when an install from it failed.
struct UpdatePrompt: View {
    private let updater = Updater.shared
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if let version = updater.promptVersion {
                Color.black.opacity(scheme == .dark ? 0.42 : 0.2)
                    .contentShape(Rectangle())
                    .transition(.opacity)
                card(version)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97)))
            }
        }
        .animation(.easeOut(duration: 0.2), value: updater.promptVersion)
    }

    private func card(_ version: String) -> some View {
        let failed: String? = if case .failed = updater.phase { updater.failure?.reason } else { nil }
        let installing = if case .installing = updater.phase { true } else { false }
        return VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 14) {
                Image(systemName: failed == nil ? "arrow.down.to.line" : "exclamationmark.triangle")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(failed == nil ? Theme.accent : Theme.warn)
                    .frame(width: 36, height: 36)
                    .background(
                        failed == nil ? Theme.accentSoft : Theme.warnSoft,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(failed == nil ? "Chargectl \(version) is available" : "The update to \(version) failed")
                        .font(.system(size: 15, weight: .semibold))
                        .accessibilityAddTraits(.isHeader)
                    Text(
                        failed == nil
                            ? "You have \(DaemonIdentity.version)."
                            : "Nothing was changed. You are still on \(DaemonIdentity.version)."
                    )
                    .font(.system(size: 12))
                    .foregroundStyle(.tertiary)
                    Text(
                        failed
                            ?? String(
                                localized:
                                    "Chargectl restarts into the new version. It’s downloaded from GitHub and checked against its signed checksum and code signature first. Later installs it when you close this window."
                            )
                    )
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 6)
                }
            }
            if installing {
                VStack(alignment: .leading, spacing: 8) {
                    ProgressView().progressViewStyle(.linear).tint(Theme.accent)
                    Text("Installing \(version)…").font(.system(size: 11.5)).foregroundStyle(.tertiary)
                }
                .padding(.top, 18)
            } else {
                HStack(spacing: 8) {
                    Button("Skip This Version") { updater.skip() }
                        .buttonStyle(SoftButtonStyle())
                    Spacer(minLength: 12)
                    Button("Later") { updater.postpone() }
                        .buttonStyle(SoftButtonStyle())
                        .keyboardShortcut(.cancelAction)
                    Button {
                        Task { await updater.installAvailable() }
                    } label: {
                        Label(
                            failed == nil ? "Restart to Update" : "Try Again",
                            systemImage: failed == nil ? "arrow.down.to.line" : "arrow.clockwise")
                    }
                    .buttonStyle(SoftButtonStyle(kind: .primary))
                    .keyboardShortcut(.defaultAction)
                }
                .padding(.top, 18)
            }
        }
        .padding(20)
        .frame(width: 440, alignment: .leading)
        .background {
            let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
            shape.fill(Theme.window)
            shape.fill(LinearGradient(colors: [Theme.cardTop, Theme.cardBottom], startPoint: .top, endPoint: .bottom))
        }
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(Theme.lineStrong))
        .shadow(color: .black.opacity(scheme == .dark ? 0.45 : 0.18), radius: 32, y: 14)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }
}

/// "Updated from A to B" at the top of every dashboard page, the first time the dashboard opens on
/// a newer version, with that version's release notes a click away. Made like the remote banners.
struct UpdatedBanner: View {
    private let updater = Updater.shared

    var body: some View {
        if let update = updater.updated {
            HStack(alignment: .center, spacing: 10) {
                Image(systemName: "checkmark.circle")
                    .foregroundStyle(Theme.accent)
                    .accessibilityHidden(true)
                Text("Updated from \(update.from) to \(update.to)")
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer(minLength: 8)
                if let notes = AppRelease.notes(update.to) {
                    Button("Release Notes") { NSWorkspace.shared.open(notes) }
                        .buttonStyle(SoftButtonStyle(small: true))
                }
                Button {
                    updater.dismissUpdated()
                } label: {
                    Image(systemName: "xmark").font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tertiary)
                .accessibilityLabel("Done")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(Theme.accentSoft, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Theme.accent.opacity(0.25))
            )
            .padding(.horizontal, 24)
            .padding(.bottom, 10)
        }
    }
}
