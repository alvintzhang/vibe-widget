import Foundation
import AppKit

// Runs AppleScript against the media apps.
//
// NSAppleScript isn't thread-safe, so every compile and execute is confined to one
// serial queue. Apple Events can also block for a while if the target app is busy —
// keeping them off the main thread is what stops the widget from stuttering.
//
// Compiled scripts are cached: compiling costs a few ms and we run these on a timer.
//
// PERMISSION: the first call triggers the macOS Automation (Apple Events) prompt. Run
// from `swift run` and the prompt is attributed to the terminal / VS Code, not to
// FetchClone — see PLAN.md §7. Once this ships as a real .app it needs
// NSAppleEventsUsageDescription in its Info.plist.
final class AppleScriptBridge {
    static let shared = AppleScriptBridge()

    // Field separator inside script return values. Unlikely to appear in a track name.
    static let separator = "~|~"

    let queue = DispatchQueue(label: "dev.fetchclone.applescript")
    private var cache: [String: NSAppleScript] = [:]

    private init() {}

    // Must be called on `queue`.
    private func script(for source: String) -> NSAppleScript? {
        if let cached = cache[source] { return cached }
        guard let compiled = NSAppleScript(source: source) else { return nil }
        cache[source] = compiled
        return compiled
    }

    // Returns the raw descriptor so callers can pull either a string or image bytes.
    @discardableResult
    func run(_ source: String) -> NSAppleEventDescriptor? {
        dispatchPrecondition(condition: .onQueue(queue))
        guard let script = script(for: source) else { return nil }
        var error: NSDictionary?
        let result = script.executeAndReturnError(&error)
        if error != nil { return nil }
        return result
    }

    func runForString(_ source: String) -> String? {
        run(source)?.stringValue
    }

    // Fire-and-forget control commands.
    func perform(_ source: String) {
        queue.async { [weak self] in _ = self?.run(source) }
    }

    // AppleScript formats reals with the *system* decimal separator, so a machine set
    // to a comma locale returns "12,5". Normalize before parsing.
    static func number(_ raw: String) -> Double {
        Double(raw.replacingOccurrences(of: ",", with: ".")) ?? 0
    }
}
