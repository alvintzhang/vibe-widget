import AppKit

// A small transparent window sitting exactly over the notch, whose only job is to
// notice a drag arriving.
//
// Why it has to exist: dropping a file means you're already holding one, so you can't
// hover the notch first to open the panel. Something has to be live while collapsed.
// The main panel can't be — it sets `ignoresMouseEvents` so it doesn't eat menu-bar
// clicks, and a window ignoring mouse events is not a drag destination either.
//
// This one is only as big as the notch itself, which on a notched Mac is the camera
// housing: dead space with nothing underneath to block. It sits one level *below* the
// main panel, so once the panel expands over it the panel takes the drop. It also
// accepts drops itself, so releasing straight onto the notch works even if that
// hand-off doesn't happen.
final class DropCatcher: NSPanel {
    init(metrics: NotchMetrics, view: DropCatcherView) {
        super.init(contentRect: metrics.notchRect,
                   styleMask: [.borderless, .nonactivatingPanel],
                   backing: .buffered,
                   defer: false)
        isFloatingPanel = true
        level = NSWindow.Level.statusBar
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = false
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        contentView = view
        orderFrontRegardless()
    }

    func place(using metrics: NotchMetrics) {
        setFrame(metrics.notchRect, display: false)
    }
}

final class DropCatcherView: NSView {
    // Called when a file drag arrives — the controller opens the panel on the Shelf tab.
    var onDragEnter: () -> Void = {}
    // Called for a drop released directly on the notch.
    var onDrop: ([URL]) -> Void = { _ in }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        registerForDraggedTypes(ShelfDrop.acceptedTypes)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    private func urls(from sender: NSDraggingInfo) -> [URL] {
        sender.draggingPasteboard.readObjects(forClasses: [NSURL.self]) as? [URL] ?? []
    }

    override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        guard !urls(from: sender).isEmpty else { return [] }
        onDragEnter()
        return .copy
    }

    override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        urls(from: sender).isEmpty ? [] : .copy
    }

    override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        let files = urls(from: sender)
        guard !files.isEmpty else { return false }
        onDrop(files)
        return true
    }
}
