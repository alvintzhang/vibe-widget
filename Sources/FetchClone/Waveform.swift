import SwiftUI

// The waveform on the Now Playing page: a row of bars mirrored about the centre line,
// rippling while music plays and settling flat when it's paused.
//
// It is NOT reading the audio. Spotify sends no signal we can tap, and capturing system
// audio means ScreenCaptureKit plus a Screen Recording prompt — too much for a decorative
// strip. So the motion is synthetic: each bar sums three sine waves at incommensurable
// frequencies, which never repeats visibly and reads as organic rather than looped.
// It is honest about play state, which is the part that actually matters.
struct Waveform: View {
    var active: Bool
    var barCount: Int = 18
    var color: Color = .white
    var barWidth: CGFloat = 2.5
    var spacing: CGFloat = 2.5

    // Idle bars aren't flat — a hairline reads as "waveform, silent" rather than "broken".
    private let restFraction: CGFloat = 0.06

    var body: some View {
        // .animation drives a redraw per display frame. The view only exists while the
        // panel is expanded, so this doesn't cost anything in the collapsed state.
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

    // Three sines with irrational-ish frequency ratios, phase-shifted along the row so
    // the motion travels sideways instead of pulsing in unison. The envelope tapers the
    // ends, which is what makes it read as a waveform rather than an equalizer.
    private func amplitude(bar: Int, time: TimeInterval) -> CGFloat {
        let x = Double(bar) / Double(max(barCount - 1, 1))
        let phase = x * 5.2

        let wave = sin(time * 3.1 + phase)
            + 0.7 * sin(time * 5.3 - phase * 1.7)
            + 0.5 * sin(time * 8.9 + phase * 0.6)

        // wave spans about ±2.2; fold to 0...1.
        let normalized = (wave / 2.2 + 1) / 2

        // Taper toward the edges.
        let envelope = 0.45 + 0.55 * sin(Double.pi * x)

        return CGFloat(0.12 + 0.88 * normalized * envelope)
    }
}
