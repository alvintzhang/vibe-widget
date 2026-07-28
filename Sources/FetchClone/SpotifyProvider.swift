import AppKit

// Spotify via AppleScript. Note the two quirks vs Music.app:
//   - `duration` is milliseconds, not seconds.
//   - artwork is an https URL, not raw bytes, so fetching it is a network call.
//     That's the one exception to the app's local-only rule (PLAN.md §7).
struct SpotifyProvider: NowPlayingProvider {
    let source: MediaSource = .spotify

    // Variable names matter here: `st`, `nd`, `rd`, `th` and `id` are AppleScript
    // ordinal/reserved words, and `set st to ...` is a compile error, not a runtime one.
    // The whole script silently returns nothing if you trip on that.
    private static let readScript = """
    tell application id "com.spotify.client"
        set playState to (player state as text)
        if playState is "stopped" then return "stopped"
        set trk to current track
        set artURL to ""
        try
            set artURL to (artwork url of trk) as text
        end try
        return \(AppleScriptBridge.join([
            "playState",
            "(name of trk)",
            "(artist of trk)",
            "(album of trk)",
            "((duration of trk) as text)",
            "((player position) as text)",
            "((id of trk) as text)",
            "artURL",
        ]))
    end tell
    """

    func snapshot() -> NowPlaying? {
        guard isRunning else { return nil }
        guard let raw = AppleScriptBridge.shared.runForString(Self.readScript) else { return nil }

        let parts = raw.components(separatedBy: AppleScriptBridge.separator)
        guard parts.count >= 7, parts[0] != "stopped" else { return nil }

        let artURL = parts.count >= 8 && !parts[7].isEmpty ? parts[7] : nil
        return NowPlaying(
            source: .spotify,
            trackID: parts[6],
            title: parts[1],
            artist: parts[2],
            album: parts[3],
            duration: AppleScriptBridge.number(parts[4]) / 1000, // ms -> s
            position: AppleScriptBridge.number(parts[5]),
            isPlaying: parts[0] == "playing",
            artworkURL: artURL,
            sampledAt: Date()
        )
    }

    // Synchronous on purpose: the caller is already on the AppleScript queue, never
    // the main thread.
    func artwork(for track: NowPlaying) -> NSImage? {
        guard let urlString = track.artworkURL, let url = URL(string: urlString) else { return nil }
        guard let data = try? Data(contentsOf: url) else { return nil }
        return NSImage(data: data)
    }

    func playPause()     { AppleScriptBridge.shared.perform(command("playpause")) }
    func nextTrack()     { AppleScriptBridge.shared.perform(command("next track")) }
    func previousTrack() { AppleScriptBridge.shared.perform(command("previous track")) }

    func seek(to seconds: TimeInterval) {
        AppleScriptBridge.shared.perform(command("set player position to \(Int(seconds))"))
    }

    private func command(_ body: String) -> String {
        "tell application id \"com.spotify.client\" to \(body)"
    }
}
