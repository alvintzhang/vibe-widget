import Foundation

// Walks ~/.claude/projects, finds the newest transcript per project, and turns each
// recently-active one into a SessionInfo.
enum TranscriptScanner {
    // How long after the last write we still show a session (30 min).
    static let activeWindow: TimeInterval = 1800

    static func scan() -> [SessionInfo] {
        let fm = FileManager.default
        let root = ClaudePaths.projectsDir
        guard let projectDirs = try? fm.contentsOfDirectory(atPath: root) else { return [] }

        let now = Date()
        var result: [SessionInfo] = []

        for dir in projectDirs {
            let full = (root as NSString).appendingPathComponent(dir)
            var isDir: ObjCBool = false
            guard fm.fileExists(atPath: full, isDirectory: &isDir), isDir.boolValue else { continue }
            guard let files = try? fm.contentsOfDirectory(atPath: full) else { continue }

            // Newest .jsonl in this project directory = its most recent session.
            var newestPath: String?
            var newestDate = Date.distantPast
            for f in files where f.hasSuffix(".jsonl") {
                let p = (full as NSString).appendingPathComponent(f)
                if let attrs = try? fm.attributesOfItem(atPath: p),
                   let m = attrs[.modificationDate] as? Date, m > newestDate {
                    newestDate = m
                    newestPath = p
                }
            }

            guard let path = newestPath else { continue }
            if now.timeIntervalSince(newestDate) > activeWindow { continue }

            result.append(TranscriptParser.parse(path: path, projectDir: dir, modified: newestDate, now: now))
        }

        // Working first, then most recently active.
        return result.sorted { a, b in
            if a.status != b.status { return rank(a.status) < rank(b.status) }
            return a.modified > b.modified
        }
    }

    private static func rank(_ s: AgentStatus) -> Int {
        switch s {
        case .working: return 0
        case .waiting: return 1
        case .idle:    return 2
        case .stale:   return 3
        }
    }
}
