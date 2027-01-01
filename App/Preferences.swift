import AppKit
import Foundation

enum PreferenceKey {
    static let showInMenuBar = "showInMenuBar"
    /// MenuBarLayout.stored. Replaced showPercentage, which up to 0.4.3 turned the percentage on and off.
    static let menuBarLayout = "menuBarLayout"
    static let legacyShowPercentage = "showPercentage"
    static let temperatureUnit = "temperatureUnit"
    static let appearance = "appearance"
    static let setupComplete = "setupComplete"
    /// On unless turned off in Settings.
    static let autoUpdate = "autoUpdate"
    /// Notifications, by kind (StatusEvent.Kind): problems and jobs on, limit reached off.
    static let notifyProblems = "notify.problems"
    static let notifyJobs = "notify.jobs"
    static let notifyLimit = "notify.limit"
    /// The smart limit looks in the calendar for trips.
    static let calendarTrips = "calendarTrips"
    /// The calibration tip shown with a limit below 80% was answered; it does not come back.
    static let calibrationTipDismissed = "calibrationTipDismissed"
    /// The version that last started; a different one means Chargectl was updated.
    static let lastLaunchedVersion = "lastLaunchedVersion"
    /// The language that last started; after a change the widgets' process is started again.
    static let lastLanguage = "lastLanguage"
    /// The version the dashboard last opened with; a newer one says "Updated to" in the status island.
    static let lastDashboardVersion = "lastDashboardVersion"
    /// When the updater last heard from GitHub.
    static let lastUpdateCheck = "lastUpdateCheck"
    /// The version put away with Skip This Version in the update prompt.
    static let skippedUpdate = "skippedUpdate"
    /// Remote prompts and banners put away with Done.
    static let remoteDone = "remoteDone"
    /// The version whose cleanup of older versions' files and keys last finished (Leftovers).
    static let dataVersion = "dataVersion"
}

enum AppearanceMode: String, CaseIterable, Identifiable {
    case system
    case light
    case dark

    var id: Self { self }
    var title: String {
        switch self {
        case .system: String(localized: "System")
        case .light: String(localized: "Light")
        case .dark: String(localized: "Dark")
        }
    }

    /// nil follows the system.
    var nsAppearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }

    static var current: AppearanceMode {
        UserDefaults.standard.string(forKey: PreferenceKey.appearance).flatMap(AppearanceMode.init) ?? .system
    }

    func apply() {
        NSApp.appearance = nsAppearance
    }
}

enum TemperatureUnit: String, CaseIterable, Identifiable {
    case celsius
    case fahrenheit

    static var systemDefault: TemperatureUnit {
        Locale.current.measurementSystem == .us ? .fahrenheit : .celsius
    }

    var id: Self { self }
    var symbol: String { self == .celsius ? "°C" : "°F" }

    func value(_ celsius: Double) -> Double {
        self == .celsius ? celsius : celsius * 9 / 5 + 32
    }

    func format(_ celsius: Double?, decimals: Int = 1) -> String {
        guard let celsius else { return "–" }
        return String(format: "%.\(decimals)f %@", locale: .current, value(celsius), symbol)
    }
}

enum Format {
    static func watts(_ watts: Double?) -> String {
        guard let watts else { return "–" }
        return String(format: "%.1f W", locale: .current, watts)
    }

    static func signedWatts(_ watts: Double) -> String {
        String(format: "%+.1f W", locale: .current, watts)
    }

    static func percent(_ fraction: Double?) -> String {
        guard let fraction else { return "–" }
        return String(format: "%.1f%%", locale: .current, fraction * 100)
    }
}
