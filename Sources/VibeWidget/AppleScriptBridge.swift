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
// Vibe Widget — see PLAN.md §7. Once this ships as a real .app it needs
// NSAppleEventsUsageDescription in its Info.plist.
final class AppleScriptBridge {
    static let shared = AppleScriptBridge()

    // Field separator inside script return values. Unlikely to appear in a track name.
    static let separator = "~|~"

    let queue = DispatchQueue(label: "dev.vibewidget.applescript")
    private var cache: [String: NSAppleScript] = [:]

    // Set VIBEWIDGET_DEBUG=1 to print script failures. Off by default so the release
    // binary stays quiet, but "denied Automation" and "nothing playing" look identical
    // from the UI, and that's exactly the bug you can't diagnose without this.
    private let debug = ProcessInfo.processInfo.environment["VIBEWIDGET_DEBUG"] == "1"

    // The same failure repeats every poll. Log each distinct one once.
    private var loggedErrors: Set<Int> = []

    // -1743 is errAEEventNotPermitted: the user denied Automation, or was never asked.
    private(set) var isPermissionDenied = false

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
        if let error = error {
            note(error)
            return nil
        }
        isPermissionDenied = false
        return result
    }

    private func note(_ error: NSDictionary) {
        let code = (error[NSAppleScript.errorNumber] as? Int) ?? 0

        // Apple Events refused. Everything downstream will fail the same way until the
        // user grants access in System Settings > Privacy & Security > Automation.
        if code == -1743 || code == -600 {
            isPermissionDenied = (code == -1743)
        }

        guard debug, loggedErrors.insert(code).inserted else { return }
        let message = (error[NSAppleScript.errorMessage] as? String) ?? "unknown"
        FileHandle.standardError.write(
            Data("[VibeWidget] AppleScript error \(code): \(message)\n".utf8))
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

    // Builds `a & "~|~" & b & "~|~" & c` as ONE AppleScript line. Splitting a long
    // expression needs the `¬` continuation character, which is easy to get subtly
    // wrong; emitting a single line sidesteps it.
    static func join(_ expressions: [String]) -> String {
        expressions.joined(separator: " & \"\(separator)\" & ")
    }
}
