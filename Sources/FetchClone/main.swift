import AppKit

// Entry point. We run as an "accessory" app: no Dock icon, no menu bar app name —
// just our floating panel under the notch. This is the standard pattern for a
// menu-bar / notch widget.
//
// Top-level code isn't main-actor isolated under the Swift 5 language mode, but it does
// run on the main thread — so tell the compiler that rather than loosening the isolation
// on AppDelegate and everything it owns. `run()` never returns, so `delegate` (which
// NSApplication only holds weakly) stays alive for the life of the process.
MainActor.assumeIsolated {
    let app = NSApplication.shared
    let delegate = AppDelegate()
    app.delegate = delegate
    app.setActivationPolicy(.accessory)
    app.run()
}
