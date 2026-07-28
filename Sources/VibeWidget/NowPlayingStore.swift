import AppKit
import SwiftUI
import Combine

// Polls the media apps and publishes what's playing.
//
// Cadence is deliberately lazy: a fast tick only while the panel is open, a slow one
// while it's collapsed (the collapsed widget just needs to know "is music playing").
// If neither app is running the tick costs an NSWorkspace lookup and nothing else —
// no Apple Events are sent.
final class NowPlayingStore: ObservableObject {
    @Published private(set) var track: NowPlaying?
    @Published private(set) var artwork: NSImage?

    // Set while the user drags the scrubber so polling doesn't yank it back.
    @Published var scrubPreview: TimeInterval?

    private let providers: [NowPlayingProvider] = [SpotifyProvider(), MusicAppProvider()]
    private var timer: Timer?
    private var artworkTrackID: String?
    private var isFast = false

    private let fastInterval: TimeInterval = 0.6
    private let slowInterval: TimeInterval = 2.5

    // MARK: - Polling

    func start() { schedule(fast: false) }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    // The panel opening/closing changes how often we ask.
    func setActive(_ active: Bool) {
        guard active != isFast || timer == nil else { return }
        schedule(fast: active)
        if active { refresh() }
    }

    private func schedule(fast: Bool) {
        timer?.invalidate()
        isFast = fast
        let t = Timer(timeInterval: fast ? fastInterval : slowInterval,
                      repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func refresh() {
        // Cheap pre-check on the main thread: skip the whole Apple Event round trip
        // when nothing is even open.
        let live = providers.filter { $0.isRunning }
        guard !live.isEmpty else {
            publish(nil)
            return
        }

        AppleScriptBridge.shared.queue.async { [weak self] in
            guard let self = self else { return }
            let snapshots = live.compactMap { $0.snapshot() }
            // Prefer whatever is actually playing; otherwise show the paused one.
            let chosen = snapshots.first(where: { $0.isPlaying }) ?? snapshots.first
            DispatchQueue.main.async { self.publish(chosen) }
        }
    }

    private func publish(_ next: NowPlaying?) {
        let changed = !(next?.isSameTrack(as: track) ?? (track == nil))
        track = next

        guard let next = next else {
            artwork = nil
            artworkTrackID = nil
            return
        }
        if changed || artworkTrackID != next.trackID {
            artwork = nil
            artworkTrackID = next.trackID
            loadArtwork(for: next)
        }
    }

    // Music.app reads artwork over Apple Events, so it has to share the script queue.
    // Spotify's is an https URL — a plain network fetch, kept off that queue so a slow
    // download can't delay a play/pause.
    private func loadArtwork(for track: NowPlaying) {
        let provider = providers.first { $0.source == track.source }
        guard let provider = provider else { return }

        let queue = track.source == .music
            ? AppleScriptBridge.shared.queue
            : DispatchQueue.global(qos: .utility)

        queue.async { [weak self] in
            let image = provider.artwork(for: track)
            DispatchQueue.main.async {
                // A new track may have started while we were loading.
                guard let self = self, self.artworkTrackID == track.trackID else { return }
                self.artwork = image
            }
        }
    }

    // MARK: - Transport

    private var current: NowPlayingProvider? {
        guard let track = track else { return nil }
        return providers.first { $0.source == track.source }
    }

    func playPause() {
        current?.playPause()
        optimisticTogglePlayState()
        refreshSoon()
    }

    func nextTrack() {
        current?.nextTrack()
        refreshSoon()
    }

    func previousTrack() {
        current?.previousTrack()
        refreshSoon()
    }

    func seek(to seconds: TimeInterval) {
        guard let track = track else { return }
        current?.seek(to: seconds)
        // Show the new position immediately; the next poll confirms it.
        self.track = NowPlaying(
            source: track.source, trackID: track.trackID, title: track.title,
            artist: track.artist, album: track.album, duration: track.duration,
            position: seconds, isPlaying: track.isPlaying,
            artworkURL: track.artworkURL, sampledAt: Date()
        )
        scrubPreview = nil
        refreshSoon()
    }

    // Flip the icon now rather than waiting up to 600ms for the next poll.
    private func optimisticTogglePlayState() {
        guard let t = track else { return }
        track = NowPlaying(
            source: t.source, trackID: t.trackID, title: t.title, artist: t.artist,
            album: t.album, duration: t.duration, position: t.position(at: Date()),
            isPlaying: !t.isPlaying, artworkURL: t.artworkURL, sampledAt: Date()
        )
    }

    // Give the player a beat to apply the command before we read it back.
    private func refreshSoon() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.refresh()
        }
    }
}
