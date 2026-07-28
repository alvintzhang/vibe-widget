import SwiftUI

// Where the beat comes from.
//
// Nothing on this Mac will tell us the real tempo. Spotify's scripting dictionary has no
// tempo field at all — the whole track vocabulary is album, artist, artwork, duration,
// popularity, and a few IDs. Music.app does expose `bpm`, but it's a user-editable ID3
// tag that reads 0 on virtually every track. The Spotify Web API's audio-features
// endpoint has real BPM, but it needs OAuth and Spotify closed it to new client IDs in
// November 2024.
//
// So this is a fixed musical pulse and it is *not* the song's tempo — a ballad and a
// drum-and-bass track drive it identically. What it is, is a seam: hand `bpm` a real
// number from anywhere (a Music.app tag, a system-audio tap, a manual tap-tempo) and
// every wave in the app follows it without the drawing code changing at all.
struct Tempo: Equatable {
    var bpm: Double

    // Mid-tempo. Quick enough to feel like music, slow enough not to look anxious.
    static let steady = Tempo(bpm: 120)

    var beatsPerSecond: Double { bpm / 60 }
}

// The waveform on the Now Playing page, and a miniature of it beside the collapsed
// notch: a row of bars mirrored about the centre line, carrying a wave that travels
// left to right, one crest per beat.
//
// It is NOT reading the audio — see Tempo above for why it can't. The motion is honest
// about play state, and honest about tempo only in the sense that it's a steady one.
struct Waveform: View {
    var active: Bool
    var tempo: Tempo = .steady
    var barCount: Int = 18
    var color: Color = .white
    var barWidth: CGFloat = 2.5
    var spacing: CGFloat = 2.5

    // How many crests are on screen at once. Keep this low enough that a crest spans
    // eight bars or more — below that the shape aliases into flicker instead of reading
    // as something travelling.
    var crests: Double = 2

    // Idle bars aren't flat — a hairline reads as "waveform, silent" rather than "broken".
    private let restFraction: CGFloat = 0.06

    var body: some View {
        // .animation drives a redraw per display frame, and pauses outright when nothing
        // is playing, so a paused track costs nothing.
        TimelineView(.animation(paused: !active)) { context in
            Canvas { ctx, size in
                draw(in: &ctx, size: size, time: context.date.timeIntervalSinceReferenceDate)
            }
        }
        .frame(width: CGFloat(barCount) * barWidth + CGFloat(barCount - 1) * spacing)
        .animation(.easeOut(duration: 0.45), value: active)
    }

    private func draw(in ctx: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let midY = size.height / 2
        let step = barWidth + spacing

        for i in 0..<barCount {
            let fraction = active ? amplitude(bar: i, time: time) : restFraction
            let height = max(barWidth, fraction * size.height)
            let rect = CGRect(x: CGFloat(i) * step,
                              y: midY - height / 2,
                              width: barWidth,
                              height: height)

            ctx.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2),
                     with: .color(color.opacity(active ? 0.55 + 0.45 * fraction : 0.3)))
        }
    }

    // One travelling wave rather than three overlapping ones.
    //
    // Every term shares the phase 2π(x·crests − beats·t), so the harmonics move *with*
    // the fundamental and the shape holds together as it slides. (The previous version
    // summed three sines at unrelated speeds, which churned in place instead of
    // travelling anywhere.) Raising t pushes a given crest toward larger x, so it runs
    // left to right; at any fixed bar the phase completes exactly one cycle per beat,
    // which is what puts the rhythm in it — the crest arriving *is* the beat.
    private func amplitude(bar: Int, time: TimeInterval) -> CGFloat {
        let x = Double(bar) / Double(max(barCount - 1, 1))
        let phase = 2 * .pi * (x * crests - tempo.beatsPerSecond * time)

        // Second and third harmonics, phased to pile up on the crest and cancel in the
        // trough. That asymmetry — tall narrow peaks over long shallow valleys — is what
        // makes it read as a waveform instead of a plain sine.
        let wave = sin(phase) - 0.34 * cos(2 * phase) - 0.16 * sin(3 * phase)

        // That sum runs -0.82...1.50, not ±1. Fold the real range to 0...1.
        let normalized = (wave + 0.82) / 2.32

        // Taper the ends so it reads as a waveform, not an equalizer.
        let envelope = 0.45 + 0.55 * sin(Double.pi * x)

        return CGFloat(0.12 + 0.88 * normalized * envelope)
    }
}
