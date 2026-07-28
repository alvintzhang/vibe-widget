import AppKit
import SwiftUI
import Combine

// The pages the expanded panel can show.
enum WidgetTab: String, CaseIterable {
    case agents
    case music
    case shelf
}

// Expanded / collapsed and which page is showing, observed by the SwiftUI content.
final class NotchState: ObservableObject {
    @Published var isExpanded = false
    @Published var tab: WidgetTab = .agents
}

// Owns the panel, the hover detection, and the file watcher.
//
// Hover: the cursor is tracked globally rather than with a tracking area, because the
// collapsed panel ignores mouse events (so it doesn't eat menu-bar clicks) and a
// window that ignores mouse events gets no tracking callbacks. Monitors do the work;
// a slow timer runs only while expanded as a safety net for cursor moves the monitors
// miss (e.g. the pointer leaving via another app's window).
@MainActor
final class NotchController {
    private let store = SessionStore()
    private let media = NowPlayingStore()
    private let shelf = ShelfStore()
    private let state = NotchState()
    private var metrics = NotchMetrics.current()
    private var panel: NotchPanel?
    private var hosting: NSHostingView<AnyView>?
    private var watcher: SessionWatcher?
    private var catcher: DropCatcher?

    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var closeTimer: Timer?

    private func makeRoot() -> AnyView {
        AnyView(
            ContentView(metrics: metrics)
                .environmentObject(store)
                .environmentObject(media)
                .environmentObject(shelf)
                .environmentObject(state)
        )
    }

    func start() {
        let hosting = NSHostingView(rootView: makeRoot())
        let panel = NotchPanel(content: hosting, metrics: metrics)
        panel.place(using: metrics)
        self.hosting = hosting
        self.panel = panel

        store.refresh()
        watcher = SessionWatcher(path: ClaudePaths.projectsDir) { [weak store] in
            store?.refresh()
        }
        watcher?.start()
        media.start()

        let catcherView = DropCatcherView(frame: .zero)
        catcherView.onDragEnter = { [weak self] in self?.dragArrived() }
        catcherView.onDrop = { [weak self] urls in
            guard let self = self else { return }
            urls.forEach { self.shelf.add($0) }
        }
        catcher = DropCatcher(metrics: metrics, view: catcherView)

        let events: NSEvent.EventTypeMask = [.mouseMoved, .leftMouseDragged, .rightMouseDragged]
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: events) { [weak self] _ in
            self?.evaluateCursor()
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: events) { [weak self] event in
            self?.evaluateCursor()
            return event
        }

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screensChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    func stop() {
        watcher?.stop()
        media.stop()
        closeTimer?.invalidate()
        if let m = globalMonitor { NSEvent.removeMonitor(m) }
        if let m = localMonitor { NSEvent.removeMonitor(m) }
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func screensChanged() {
        metrics = NotchMetrics.current()
        hosting?.rootView = makeRoot()
        panel?.place(using: metrics)
        catcher?.place(using: metrics)
    }

    // A file is being dragged over the notch: open on the Shelf so there's somewhere to
    // let go of it. The panel takes over as the drop target once it's covering us.
    private func dragArrived() {
        state.tab = .shelf
        setExpanded(true)
    }

    private func evaluateCursor() {
        let point = NSEvent.mouseLocation
        if state.isExpanded {
            if !metrics.stayOpenZone.contains(point) { setExpanded(false) }
        } else if metrics.hotZone.contains(point) {
            setExpanded(true)
        }
    }

    private func setExpanded(_ expanded: Bool) {
        guard state.isExpanded != expanded else { return }

        // Take mouse events only while open, so the collapsed widget never blocks the
        // menu bar underneath it.
        panel?.ignoresMouseEvents = !expanded

        withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
            state.isExpanded = expanded
        }

        // Poll the media apps hard only while the panel is visible.
        media.setActive(expanded)

        closeTimer?.invalidate()
        if expanded {
            store.refresh()
            closeTimer = Timer.scheduledTimer(withTimeInterval: 0.3, repeats: true) { [weak self] _ in
                self?.evaluateCursor()
            }
            RunLoop.main.add(closeTimer!, forMode: .common)
        }
    }
}
