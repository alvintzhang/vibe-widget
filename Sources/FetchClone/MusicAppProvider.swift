import AppKit

// Apple Music via AppleScript. Durations are already in seconds here, and artwork
// comes back as raw bytes — no network call, unlike Spotify.
struct MusicAppProvider: NowPlayingProvider {
    let source: MediaSource = .music

    // See SpotifyProvider: `st` is an AppleScript ordinal word and won't compile.
    private static let readScript = """
    tell application id "com.apple.Music"
        set playState to (player state as text)
        if playState is "stopped" then return "stopped"
        set trk to current track
        set trackKey to ""
        try
            set trackKey to (persistent ID of trk) as text
        end try
        return \(AppleScriptBridge.join([
            "playState",
            "(name of trk)",
            "(artist of trk)",
            "(album of trk)",
            "((duration of trk) as text)",
            "((player position) as text)",
            "trackKey",
        ]))
    end tell
    """

    private static let artworkScript = """
    tell application id "com.apple.Music"
        try
            return (raw data of artwork 1 of current track)
        on error
            return ""
        end try
    end tell
    """

    func snapshot() -> NowPlaying? {
        guard isRunning else { return nil }
        guard let raw = AppleScriptBridge.shared.runForString(Self.readScript) else { return nil }

        let parts = raw.components(separatedBy: AppleScriptBridge.separator)
        guard parts.count >= 7, parts[0] != "stopped" else { return nil }

        return NowPlaying(
            source: .music,
            // Fall back to title+album when there's no persistent ID (streamed radio).
            trackID: parts[6].isEmpty ? "\(parts[1])|\(parts[3])" : parts[6],
            title: parts[1],
            artist: parts[2],
            album: parts[3],
            duration: AppleScriptBridge.number(parts[4]),
            position: AppleScriptBridge.number(parts[5]),
            isPlaying: parts[0] == "playing",
            artworkURL: nil,
            sampledAt: Date()
        )
    }

    func artwork(for track: NowPlaying) -> NSImage? {
        guard let descriptor = AppleScriptBridge.shared.run(Self.artworkScript) else { return nil }
        let data = descriptor.data
        guard !data.isEmpty else { return nil }
        return NSImage(data: data)
    }

    func playPause()     { AppleScriptBridge.shared.perform(command("playpause")) }
    func nextTrack()     { AppleScriptBridge.shared.perform(command("next track")) }
    func previousTrack() { AppleScriptBridge.shared.perform(command("previous track")) }

    func seek(to seconds: TimeInterval) {
        AppleScriptBridge.shared.perform(command("set player position to \(Int(seconds))"))
    }

    private func command(_ body: String) -> String {
        "tell application id \"com.apple.Music\" to \(body)"
    }
}
