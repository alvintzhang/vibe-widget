import AppKit

// Entry point. We run as an "accessory" app: no Dock icon, no menu bar app name —
// just our floating panel under the notch. This is the standard pattern for a
// menu-bar / notch widget.
let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
