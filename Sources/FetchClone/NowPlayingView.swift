import SwiftUI

// The Now Playing page: artwork on the left, track info + scrubber + transport in the
// middle, activity bars on the right. Laid out to match the Notch Box reference.
struct NowPlayingView: View {
    @EnvironmentObject var media: NowPlayingStore
    let contentHeight: CGFloat

    var body: some View {
        if let track = media.track {
            playing(track)
        } else {
            empty
        }
    }

    // MARK: - Playing

    private func playing(_ track: NowPlaying) -> some View {
        HStack(spacing: 14) {
            Artwork(image: media.artwork, side: contentHeight)

            VStack(spacing: 3) {
                Text(track.title)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .truncationMode(.tail)

                Text(track.subtitle)
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.5))
                    .lineLimit(1)
                    .truncationMode(.tail)

                Spacer(minLength: 4)
                Scrubber(track: track)
                Spacer(minLength: 4)
                transport(track)
            }
            .frame(maxWidth: .infinity)

            Waveform(active: track.isPlaying)
                .frame(height: contentHeight * 0.62)
        }
    }

    private func transport(_ track: NowPlaying) -> some View {
        HStack(spacing: 24) {
            TransportButton(symbol: "backward.end.fill", size: 13) { media.previousTrack() }
            TransportButton(symbol: track.isPlaying ? "pause.fill" : "play.fill", size: 17) {
                media.playPause()
            }
            TransportButton(symbol: "forward.end.fill", size: 13) { media.nextTrack() }
        }
    }

    // MARK: - Nothing playing

    private var empty: some View {
        HStack(spacing: 14) {
            Artwork(image: nil, side: contentHeight)
            VStack(alignment: .leading, spacing: 4) {
                Text("Nothing playing")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundColor(.white.opacity(0.75))
                Text("Open Spotify or Music and press play.")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.4))
            }
            Spacer(minLength: 0)
        }
    }
}

// MARK: - Pieces

private struct Artwork: View {
    let image: NSImage?
    let side: CGFloat

    var body: some View {
        RoundedRectangle(cornerRadius: 9, style: .continuous)
            .fill(Color.white.opacity(0.07))
            .frame(width: side, height: side)
            .overlay(
                Group {
                    if let image = image {
                        Image(nsImage: image)
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                    } else {
                        Image(systemName: "music.note")
                            .font(.system(size: side * 0.3, weight: .medium))
                            .foregroundColor(.white.opacity(0.22))
                    }
                }
            )
            .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
    }
}

private struct TransportButton: View {
    let symbol: String
    let size: CGFloat
    let action: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: size, weight: .medium))
                .foregroundColor(.white.opacity(hovering ? 1 : 0.85))
                .frame(width: size + 12, height: size + 12)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}

// Elapsed / remaining either side of a draggable progress bar. The playhead is
// extrapolated from the last sample so it moves smoothly between polls.
private struct Scrubber: View {
    @EnvironmentObject var media: NowPlayingStore
    let track: NowPlaying

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.2)) { context in
            let live = media.scrubPreview ?? track.position(at: context.date)
            let fraction = track.duration > 0 ? min(max(live / track.duration, 0), 1) : 0

            HStack(spacing: 8) {
                Text(formatTime(live))
                    .frame(width: 34, alignment: .leading)
                bar(fraction: fraction)
                Text("-" + formatTime(max(track.duration - live, 0)))
                    .frame(width: 38, alignment: .trailing)
            }
            .font(.system(size: 9, weight: .medium))
            .foregroundColor(.white.opacity(0.45))
        }
    }

    private func bar(fraction: Double) -> some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.18))
                    .frame(height: 3)
                Capsule()
                    .fill(Color.white.opacity(0.85))
                    .frame(width: geo.size.width * fraction, height: 3)
            }
            .frame(height: geo.size.height, alignment: .center)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard track.duration > 0 else { return }
                        let pct = min(max(value.location.x / geo.size.width, 0), 1)
                        media.scrubPreview = pct * track.duration
                    }
                    .onEnded { value in
                        guard track.duration > 0 else { return }
                        let pct = min(max(value.location.x / geo.size.width, 0), 1)
                        media.seek(to: pct * track.duration)
                    }
            )
        }
        .frame(height: 12)
    }
}
