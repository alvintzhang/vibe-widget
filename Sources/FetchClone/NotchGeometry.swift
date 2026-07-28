import AppKit

// Where the notch is and how big the widget gets.
//
// On a notched Mac, AppKit reports the two menu-bar strips either side of the camera
// housing (auxiliaryTopLeftArea / auxiliaryTopRightArea). The gap between them IS the
// notch. On a Mac without one we fake a notch of the same proportions at top-center so
// the widget behaves identically.
struct NotchMetrics {
    let screen: NSScreen
    let notchRect: CGRect      // screen coordinates
    let hasRealNotch: Bool

    // How far the collapsed indicators stick out either side of the notch.
    let flank: CGFloat = 34
    // Extra slop on the hover hot zone so it's easy to hit.
    let hotZoneSlop: CGFloat = 12

    // The dropped-down panel.
    let expandedWidth: CGFloat = 560
    let expandedHeight: CGFloat = 156

    var notchWidth: CGFloat { notchRect.width }
    var notchHeight: CGFloat { notchRect.height }

    // The window is always this size; the content decides what's drawn inside it.
    var windowFrame: CGRect {
        let f = screen.frame
        return CGRect(x: f.midX - expandedWidth / 2,
                      y: f.maxY - expandedHeight,
                      width: expandedWidth,
                      height: expandedHeight)
    }

    // Cursor inside here (while collapsed) opens the panel.
    var hotZone: CGRect {
        notchRect.insetBy(dx: -(flank + hotZoneSlop), dy: 0)
    }

    // Cursor outside here (while expanded) closes it. A little taller than the window
    // so a fast downward flick doesn't slam it shut.
    var stayOpenZone: CGRect {
        windowFrame.insetBy(dx: -8, dy: -8)
    }

    static func current(for screen: NSScreen? = nil) -> NotchMetrics {
        let s = screen ?? NSScreen.main ?? NSScreen.screens[0]
        let f = s.frame

        if let left = s.auxiliaryTopLeftArea,
           let right = s.auxiliaryTopRightArea,
           right.minX > left.maxX {
            let rect = CGRect(x: left.maxX,
                              y: f.maxY - left.height,
                              width: right.minX - left.maxX,
                              height: left.height)
            return NotchMetrics(screen: s, notchRect: rect, hasRealNotch: true)
        }

        // No notch: carve out a same-sized slot under the menu bar.
        let height = max(s.safeAreaInsets.top, 24)
        let width: CGFloat = 185
        let rect = CGRect(x: f.midX - width / 2,
                          y: f.maxY - height,
                          width: width,
                          height: height)
        return NotchMetrics(screen: s, notchRect: rect, hasRealNotch: false)
    }
}
