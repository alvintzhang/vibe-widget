import SwiftUI

// The Agents page: one row per live Claude Code session.
struct AgentsView: View {
    @EnvironmentObject var store: SessionStore
    let contentHeight: CGFloat

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if store.sessions.isEmpty {
                Spacer(minLength: 0)
                Text("No active sessions")
                    .font(.system(size: 11))
                    .foregroundColor(.white.opacity(0.35))
                    .frame(maxWidth: .infinity, alignment: .center)
                Spacer(minLength: 0)
            } else {
                ForEach(store.sessions.prefix(4)) { session in
                    SessionRow(session: session)
                }
                Spacer(minLength: 0)
            }
        }
        .frame(height: contentHeight, alignment: .top)
    }
}

private struct SessionRow: View {
    let session: SessionInfo

    var body: some View {
        HStack(spacing: 9) {
            Circle()
                .fill(session.status.color)
                .frame(width: 8, height: 8)
            Text(session.title)
                .font(.system(size: 12))
                .foregroundColor(.white.opacity(0.88))
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 8)
            Text(session.project)
                .font(.system(size: 10))
                .foregroundColor(.white.opacity(0.35))
                .lineLimit(1)
                .truncationMode(.head)
                .frame(maxWidth: 150, alignment: .trailing)
        }
        .frame(height: 22)
    }
}

extension AgentStatus {
    var color: Color {
        switch self {
        case .working: return .red
        case .waiting: return .yellow
        case .idle:    return .green
        case .stale:   return Color.white.opacity(0.35)
        }
    }
}

extension SessionStore {
    var isAnyWorking: Bool { sessions.contains { $0.status == .working } }

    // One dot for the collapsed state: the most urgent status across all sessions.
    var summaryColor: Color {
        if sessions.contains(where: { $0.status == .waiting }) { return .yellow }
        if isAnyWorking { return .red }
        if sessions.contains(where: { $0.status == .idle }) { return .green }
        return Color.white.opacity(0.35)
    }
}
