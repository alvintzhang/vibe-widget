import SwiftUI

// The widget. Two states in one fixed-size window:
//
//   collapsed — the black body sits exactly over the physical notch (invisible), with
//               small indicators flanking it in the menu bar. What they show follows
//               the selected tab.
//   expanded  — the body grows down out of the notch into a panel: tab switcher in the
//               strip left of the notch, page content below it.
//
// The window never changes size; only this view does. See NotchPanel for why.
struct ContentView: View {
    @EnvironmentObject var store: SessionStore
    @EnvironmentObject var media: NowPlayingStore
    @EnvironmentObject var shelf: ShelfStore
    @EnvironmentObject var notch: NotchState
    let metrics: NotchMetrics

    private var bodyWidth: CGFloat { notch.isExpanded ? metrics.expandedWidth : metrics.notchWidth }
    private var bodyHeight: CGFloat { notch.isExpanded ? metrics.expandedHeight : metrics.notchHeight }

    var body: some View {
        ZStack(alignment: .top) {
            NotchShape(cornerRadius: notch.isExpanded ? 18 : 10)
                .fill(Color.black)
                .frame(width: bodyWidth, height: bodyHeight)
                .shadow(color: .black.opacity(notch.isExpanded ? 0.45 : 0),
                        radius: 18, y: 8)

            if notch.isExpanded {
                ExpandedView(metrics: metrics)
                    .frame(width: metrics.expandedWidth, height: metrics.expandedHeight)
                    .transition(.opacity)
            } else {
                CollapsedView(metrics: metrics)
                    .transition(.opacity)
            }
        }
        .frame(width: metrics.expandedWidth, height: metrics.expandedHeight, alignment: .top)
    }
}

// MARK: - Collapsed

// Two small indicators either side of the notch, inside the menu bar strip.
private struct CollapsedView: View {
    @EnvironmentObject var store: SessionStore
    @EnvironmentObject var media: NowPlayingStore
    @EnvironmentObject var shelf: ShelfStore
    @EnvironmentObject var notch: NotchState
    let metrics: NotchMetrics

    var body: some View {
        HStack(spacing: 0) {
            Spacer(minLength: 0)

            leftIndicator
                .frame(width: metrics.flank, alignment: .trailing)
                .padding(.trailing, 6)

            Color.clear.frame(width: metrics.notchWidth)

            rightIndicator
                .frame(width: metrics.flank, alignment: .leading)
                .padding(.leading, 6)

            Spacer(minLength: 0)
        }
        .frame(height: metrics.notchHeight)
    }

    private var isActive: Bool {
        switch notch.tab {
        case .agents: return store.isAnyWorking
        case .music:  return media.track?.isPlaying ?? false
        case .shelf:  return false
        }
    }

    private var tint: Color {
        notch.tab == .agents ? store.summaryColor : .white
    }

    // Music gets a miniature of the Now Playing waveform — same wave, same beat, just
    // fewer bars and one crest instead of two, so it stays legible at 31pt wide. The
    // other two tabs keep the bouncing bars; nothing about them changes.
    @ViewBuilder private var rightIndicator: some View {
        if notch.tab == .music {
            Waveform(active: isActive,
                     barCount: 9,
                     color: tint,
                     barWidth: 2,
                     spacing: 1.6,
                     crests: 1)
                .frame(height: 14)
        } else {
            ActivityBars(active: isActive, color: tint, maxHeight: 14)
        }
    }

    @ViewBuilder private var leftIndicator: some View {
        switch notch.tab {
        case .agents:
            HStack(spacing: 4) {
                if store.sessions.count > 1 {
                    Text("\(store.sessions.count)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.75))
                }
                Circle()
                    .fill(store.summaryColor)
                    .frame(width: 6, height: 6)
            }
            .opacity(store.sessions.isEmpty ? 0.35 : 1)

        case .music:
            // Mirrors the reference: a tiny album thumbnail hugging the notch.
            Group {
                if let art = media.artwork {
                    Image(nsImage: art)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 18, height: 18)
                        .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                } else {
                    Image(systemName: "music.note")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundColor(.white.opacity(media.track == nil ? 0.3 : 0.8))
                }
            }

        case .shelf:
            HStack(spacing: 4) {
                if !shelf.items.isEmpty {
                    Text("\(shelf.items.count)")
                        .font(.system(size: 10, weight: .semibold, design: .rounded))
                        .foregroundColor(.white.opacity(0.75))
                }
                Image(systemName: "tray.fill")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundColor(.white.opacity(shelf.items.isEmpty ? 0.3 : 0.8))
            }
        }
    }
}

// MARK: - Expanded

private struct ExpandedView: View {
    @EnvironmentObject var store: SessionStore
    @EnvironmentObject var media: NowPlayingStore
    @EnvironmentObject var shelf: ShelfStore
    @EnvironmentObject var notch: NotchState
    let metrics: NotchMetrics

    // What's left of the panel once the notch strip and padding are taken out.
    private var contentHeight: CGFloat {
        metrics.expandedHeight - metrics.notchHeight - 8 - 14
    }

    var body: some View {
        VStack(spacing: 0) {
            topStrip
            Group {
                switch notch.tab {
                case .agents: AgentsView(contentHeight: contentHeight)
                case .music:  NowPlayingView(contentHeight: contentHeight)
                case .shelf:  ShelfView(contentHeight: contentHeight)
                }
            }
            .frame(height: contentHeight)
            .padding(.horizontal, 18)
            .padding(.bottom, 14)
        }
    }

    // The 32pt band across the top. The centre is behind the camera housing, so only
    // the two side strips get content: tabs on the left, context label on the right.
    private var topStrip: some View {
        HStack(spacing: 0) {
            HStack(spacing: 4) {
                TabButton(tab: .agents, symbol: "chevron.left.forwardslash.chevron.right")
                TabButton(tab: .music, symbol: "music.note")
                TabButton(tab: .shelf, symbol: "tray.fill")
                Spacer(minLength: 0)
            }
            .padding(.leading, 14)
            .frame(width: sideStripWidth, alignment: .leading)

            Color.clear.frame(width: metrics.notchWidth)

            HStack(spacing: 0) {
                Spacer(minLength: 0)
                Text(contextLabel)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundColor(.white.opacity(0.35))
                    .lineLimit(1)
            }
            .padding(.trailing, 14)
            .frame(width: sideStripWidth, alignment: .trailing)
        }
        .frame(height: metrics.notchHeight)
        .padding(.bottom, 8)
    }

    private var sideStripWidth: CGFloat {
        (metrics.expandedWidth - metrics.notchWidth) / 2
    }

    private var contextLabel: String {
        switch notch.tab {
        case .agents:
            return store.sessions.isEmpty ? "Claude Code" : "\(store.sessions.count) active"
        case .music:
            return media.track?.source.displayName ?? "Spotify · Music"
        case .shelf:
            let n = shelf.items.count
            return n == 0 ? "Shelf" : "\(n) file\(n == 1 ? "" : "s")"
        }
    }
}

private struct TabButton: View {
    @EnvironmentObject var notch: NotchState
    let tab: WidgetTab
    let symbol: String

    @State private var hovering = false

    private var selected: Bool { notch.tab == tab }

    var body: some View {
        Button {
            withAnimation(.easeOut(duration: 0.16)) { notch.tab = tab }
        } label: {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.white.opacity(selected ? 0.95 : hovering ? 0.6 : 0.35))
                .frame(width: 24, height: 20)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color.white.opacity(selected ? 0.13 : 0))
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering = $0 }
    }
}
