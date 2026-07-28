import Foundation

// Where Claude Code stores its session transcripts.
// One directory per project, one .jsonl file per session — the same location no
// matter whether the session was launched from a terminal, VS Code, or elsewhere.
enum ClaudePaths {
    static var projectsDir: String {
        (NSHomeDirectory() as NSString).appendingPathComponent(".claude/projects")
    }
}
