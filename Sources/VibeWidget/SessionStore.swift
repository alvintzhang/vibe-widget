import Foundation
import Combine

// Observable model the SwiftUI view binds to. Scans off the main thread, publishes
// results on the main thread.
final class SessionStore: ObservableObject {
    @Published var sessions: [SessionInfo] = []

    func refresh() {
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let scanned = TranscriptScanner.scan()
            DispatchQueue.main.async {
                self?.sessions = scanned
            }
        }
    }
}
