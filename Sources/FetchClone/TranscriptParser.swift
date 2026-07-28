import Foundation

// Reads the tail of one transcript and infers status + labels.
//
// This is a FIRST-PASS heuristic (see PLAN.md §5). It's deliberately simple and will
// be refined against real transcripts. The point for M1 is a dot that visibly reacts.
enum TranscriptParser {
    static func parse(path: String, projectDir: String, modified: Date, now: Date) -> SessionInfo {
        let lines = tail(path: path, maxBytes: 64 * 1024)

        var title: String?
        var project: String?
        var lastConvType: String?          // "assistant" or "user"
        var lastAssistantHadToolUse = false

        for line in lines {
            guard let data = line.data(using: .utf8),
                  let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let type = obj["type"] as? String else { continue }

            // Real project name from the working directory when available.
            if let cwd = obj["cwd"] as? String, !cwd.isEmpty {
                project = (cwd as NSString).lastPathComponent
            }
            // Human title Claude Code assigns to the session.
            if type == "ai-title", let ai = obj["aiTitle"] as? String, !ai.isEmpty {
                title = ai
            }

            if type == "assistant" || type == "user" {
                lastConvType = type
                if type == "assistant",
                   let msg = obj["message"] as? [String: Any],
                   let content = msg["content"] as? [[String: Any]] {
                    lastAssistantHadToolUse = content.contains { ($0["type"] as? String) == "tool_use" }
                } else {
                    lastAssistantHadToolUse = false
                }
            }
        }

        let recency = now.timeIntervalSince(modified)
        let status = inferStatus(recency: recency,
                                 lastConvType: lastConvType,
                                 assistantHadToolUse: lastAssistantHadToolUse)

        let resolvedProject = project ?? decodeProjectName(projectDir)
        return SessionInfo(
            id: path,
            title: title ?? resolvedProject,
            project: resolvedProject,
            status: status,
            modified: modified
        )
    }

    private static func inferStatus(recency: TimeInterval,
                                    lastConvType: String?,
                                    assistantHadToolUse: Bool) -> AgentStatus {
        if recency < 4 { return .working }            // file is being written right now
        if recency > 900 { return .stale }            // >15 min: gone quiet
        if lastConvType == "assistant" && assistantHadToolUse { return .working }
        if lastConvType == "user" { return .working }  // user replied; agent about to work
        return .idle                                   // assistant finished its turn
    }

    // Read the last maxBytes of a file and split into whole lines. Cheap even for the
    // multi-MB transcripts, since we never read the whole file.
    private static func tail(path: String, maxBytes: Int) -> [String] {
        guard let fh = FileHandle(forReadingAtPath: path) else { return [] }
        defer { try? fh.close() }

        let end = (try? fh.seekToEnd()) ?? 0
        let start = end > UInt64(maxBytes) ? end - UInt64(maxBytes) : 0
        try? fh.seek(toOffset: start)
        let data = (try? fh.readToEnd()) ?? Data()

        guard let str = String(data: data, encoding: .utf8) else { return [] }
        var lines = str.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        // If we started mid-file, the first line is probably a partial — drop it.
        if start > 0 && !lines.isEmpty { lines.removeFirst() }
        return lines
    }

    // Fallback: "-Users-alvinzhang-projects-cartography-game" -> "cartography-game".
    private static func decodeProjectName(_ dir: String) -> String {
        var s = dir
        if s.hasPrefix("-") { s.removeFirst() }
        let parts = s.components(separatedBy: "-")
        if let idx = parts.lastIndex(of: "projects"), idx + 1 < parts.count {
            return parts[(idx + 1)...].joined(separator: "-")
        }
        return parts.last ?? dir
    }
}
