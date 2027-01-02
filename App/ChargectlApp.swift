import SwiftUI

@main
struct ChargectlApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @State private var model: AppModel
    @AppStorage(PreferenceKey.showInMenuBar) private var showInMenuBar = true

    init() {
        CommandLineActions.runIfRequested()
        #if DEBUG
            // Before the model exists, so rendering never starts the refresh loop or the updater.
            DesignRender.runIfRequested()
        #endif
        #if DEBUG
            // Debug builds started with --demo show sample data everywhere and never talk to the
            // helper, so they can be tried without changing how the Mac charges.
            if Setup.isDemo {
                let model = Sample.model(manyLogs: true)
                if CommandLine.arguments.contains("--live-readings") { model.varyReadings() }
                if CommandLine.arguments.contains("--update-available") {
                    Updater.shared.preview(.available(Updater.sampleVersion))
                }
                if CommandLine.arguments.contains("--whats-new") { Updater.shared.previewUpdated() }
                _model = State(initialValue: model)
                return
            }
        #endif
        _model = State(initialValue: AppModel())
    }

    var body: some Scene {
        MenuBarExtra(isInserted: $showInMenuBar) {
            WindowContent(dropsContentWhenClosed: false) { MenuContent(model: model) }
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)

        // Shown on every launch until setup is finished.
        Window("Welcome to Chargectl", id: WindowID.welcome) {
            WelcomeView(model: model)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(Setup.isNeeded ? .presented : .suppressed)
        .restorationBehavior(.disabled)
        .handlesExternalEvents(matching: [WindowID.welcome])

        Window("Chargectl", id: WindowID.dashboard) {
            DashboardView(model: model)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentMinSize)
        .defaultSize(width: 1080, height: 740)
        .defaultLaunchBehavior(Setup.isDemo || !(showInMenuBar || Setup.isNeeded) ? .presented : .suppressed)
        .restorationBehavior(.disabled)
        .handlesExternalEvents(matching: [WindowID.dashboard])
        .commands {
            CommandGroup(replacing: .appSettings) {
                Button("Settings…") { NSWorkspace.shared.open(WindowID.settingsURL) }
                    .keyboardShortcut(",", modifiers: .command)
            }
        }
    }
}

enum WindowID {
    static let dashboard = "dashboard"
    static let welcome = "welcome"
    /// Opening these URLs shows a window, also when no SwiftUI view is on screen to call openWindow.
    static let dashboardURL = URL(string: "chargectl://dashboard")!
    static let settingsURL = URL(string: "chargectl://dashboard/settings")!
    static let welcomeURL = URL(string: "chargectl://welcome")!
}

/// First-run setup: the welcome window opens on every launch until the user finished it and the
/// helper is installed.
enum Setup {
    /// Debug builds started with --demo (every run from Xcode): sample data, no helper, and
    /// the dashboard opens right away.
    static var isDemo: Bool {
        #if DEBUG
            CommandLine.arguments.contains("--demo")
        #else
            false
        #endif
    }

    /// Debug builds started with --background (scripts/measure-cpu.sh) show their windows
    /// without making Chargectl the active app, and on the Mac's own screen when another display
    /// is connected, so a measurement stays out of the way of whoever is using the Mac.
    static var staysInBackground: Bool {
        #if DEBUG
            CommandLine.arguments.contains("--background")
        #else
            false
        #endif
    }

    /// Debug builds started with --appear-active draw the dashboard as if Chargectl were the app in
    /// front, also while it stays in the background.
    static var appearsActive: Bool {
        #if DEBUG
            CommandLine.arguments.contains("--appear-active")
        #else
            false
        #endif
    }

    static var isNeeded: Bool {
        if isDemo { return false }
        return !UserDefaults.standard.bool(forKey: PreferenceKey.setupComplete)
            || ServiceInstaller().registration != .enabled
    }

    static func finish() {
        UserDefaults.standard.set(true, forKey: PreferenceKey.setupComplete)
    }
}
