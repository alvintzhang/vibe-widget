import Foundation

// Status of a single Claude Code session, mapped to a dot color in the UI.
enum AgentStatus: Equatable {
    case working   // red    — actively producing output / running a tool
    case waiting   // yellow — needs the user (reserved; refined in later milestones)
    case idle      // green  — turn complete, nothing running
    case stale     // gray   — no activity for a while
}

// One row in the widget.
struct SessionInfo: Identifiable {
    let id: String        // transcript file path (stable per session)
    let title: String     // aiTitle if present, else the project folder name
    let project: String   // project folder name (from cwd)
    let status: AgentStatus
    let modified: Date
}
