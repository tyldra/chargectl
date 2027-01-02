import Foundation

// Chargectl Service: the root launch daemon that enforces charge settings, also while the
// app is closed. The app talks to it over XPC.

// The helper runs from inside the app, so it would find the app's translations. Its log stays in
// English: the app recognizes and translates these lines (HelperText), and bug reports stay readable.
LanguageOverride.use(["en"])

let controller = ChargeController(store: .system)
if CommandLine.arguments.contains("--restore") {
    // The reason is in the helper's log; the status tells a script that charging may still be off.
    exit(controller.restoreForUninstall(macOSLimit: MacOSChargeLimit()) ? 0 : 1)
}
let service = DaemonService(controller: controller)
let listener = NSXPCListener(machServiceName: DaemonIdentity.machService)
listener.setConnectionCodeSigningRequirement(DaemonIdentity.clientRequirement(team: CodeSigning.ownTeam()))
listener.delegate = service
listener.resume()

// launchd sends SIGTERM on unregister, update and shutdown: hand wall power back first.
signal(SIGTERM, SIG_IGN)
let termination = DispatchSource.makeSignalSource(signal: SIGTERM, queue: .main)
termination.setEventHandler {
    MainActor.assumeIsolated {
        controller.shutdown()
        exit(0)
    }
}
termination.resume()

controller.start()
RunLoop.main.run()
