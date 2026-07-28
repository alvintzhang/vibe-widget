import AppKit

// Which player a snapshot came from. Bundle IDs are used to check whether the app is
// running *before* we talk to it — `tell application ...` would launch it otherwise.
enum MediaSource: String, Equatable {
    case spotify
    case music

    var displayName: String {
        switch self {
        case .spotify: return "Spotify"
        case .music:   return "Music"
        }
    }

    var bundleID: String {
        switch self {
        case .spotify: return "com.spotify.client"
        case .music:   return "com.apple.Music"
        }
    }
}

// One reading of what's playing. Position is a point-in-time sample; the view
// extrapolates from `sampledAt` so the scrubber moves smoothly between polls.
struct NowPlaying: Equatable {
    let source: MediaSource
    let trackID: String
    let title: String
    let artist: String
    let album: String
    let duration: TimeInterval
    let position: TimeInterval
    let isPlaying: Bool
    let artworkURL: String?
    let sampledAt: Date

    // Where the playhead is *now*, assuming it kept moving since we sampled.
    func position(at now: Date) -> TimeInterval {
        guard isPlaying else { return position }
        let drifted = position + now.timeIntervalSince(sampledAt)
        return min(max(drifted, 0), max(duration, 0))
    }

    var subtitle: String {
        album.isEmpty ? artist : "\(artist) — \(album)"
    }

    // Same track still loaded? Used to decide whether to reuse cached artwork.
    func isSameTrack(as other: NowPlaying?) -> Bool {
        guard let other = other else { return false }
        return other.source == source && other.trackID == trackID
    }
}

protocol NowPlayingProvider {
    var source: MediaSource { get }
    func snapshot() -> NowPlaying?
    func artwork(for track: NowPlaying) -> NSImage?
    func playPause()
    func nextTrack()
    func previousTrack()
    func seek(to seconds: TimeInterval)
}

extension NowPlayingProvider {
    // Never talk to an app that isn't already open.
    var isRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == source.bundleID }
    }
}

func formatTime(_ seconds: TimeInterval) -> String {
    guard seconds.isFinite, seconds >= 0 else { return "0:00" }
    let total = Int(seconds.rounded())
    return String(format: "%d:%02d", total / 60, total % 60)
}
