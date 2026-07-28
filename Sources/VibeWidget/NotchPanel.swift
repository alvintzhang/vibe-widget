import AppKit

// The window the widget lives in.
//
// It's always the full expanded size and pinned flush to the top of the screen —
// only the *content* grows and shrinks. That way there's no window-resize animation
// fighting the SwiftUI spring, and the panel can draw over the menu bar.
//
// While collapsed it ignores mouse events entirely so menu-bar clicks pass straight
// through; hover is detected by NotchController watching the global cursor position.
final class NotchPanel: NSPanel {
    init(content: NSView, metrics: NotchMetrics) {
        super.init(
            contentRect: metrics.windowFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        isFloatingPanel = true
        // Above the menu bar (.mainMenu is 24, .statusBar is 25) so the panel can
        // cover it and read as one surface with the notch.
        level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue + 1)
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false                   // the SwiftUI body draws its own
        hidesOnDeactivate = false
        isMovableByWindowBackground = false // it belongs at the notch, not wherever
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = true           // collapsed by default
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]

        content.wantsLayer = true
        contentView = content
    }

    // Borderless panels can't become key by default; SwiftUI buttons need it.
    override var canBecomeKey: Bool { true }

    func place(using metrics: NotchMetrics) {
        setFrame(metrics.windowFrame, display: true)
        orderFrontRegardless()
    }
}
