import SwiftUI

// Four bars that bounce while something is happening — an agent working, or music
// playing — and go flat when it isn't. Shared by both tabs and both notch states.
struct ActivityBars: View {
    let active: Bool
    var color: Color = .white
    var maxHeight: CGFloat = 16

    @State private var phase = false

    private let scale: [CGFloat] = [0.45, 0.85, 0.6, 1.0]

    var body: some View {
        HStack(alignment: .center, spacing: 2) {
            ForEach(scale.indices, id: \.self) { i in
                Capsule()
                    .fill(color.opacity(active ? 0.95 : 0.4))
                    .frame(width: 2.5, height: barHeight(i))
                    .animation(
                        active
                            ? .easeInOut(duration: 0.42 + Double(i) * 0.07)
                                .repeatForever(autoreverses: true)
                            : .easeOut(duration: 0.2),
                        value: phase
                    )
            }
        }
        .frame(height: maxHeight)
        .onAppear { phase = true }
    }

    private func barHeight(_ i: Int) -> CGFloat {
        guard active else { return 3 }
        let base = scale[i] * maxHeight
        return phase ? base : base * 0.35
    }
}
