import AppKit
import SwiftUI
import QuickLookThumbnailing
import UniformTypeIdentifiers

// One parked file.
//
// Each item lives in its own UUID-named directory so the original filename survives
// intact — two files called "screenshot.png" don't collide, and dragging back out gives
// the other app the real name rather than "screenshot-2.png".
struct ShelfItem: Identifiable, Equatable {
    let id: String          // the container directory name
    let url: URL
    let addedAt: Date

    var name: String { url.lastPathComponent }
    var type: UTType? { UTType(filenameExtension: url.pathExtension) }

    static func == (a: ShelfItem, b: ShelfItem) -> Bool { a.id == b.id }
}

// Holds the parked files and their thumbnails.
//
// Dropped files are *copied* into Application Support, so the shelf keeps working after
// you move or delete the original — and emptying the shelf never touches your files.
@MainActor
final class ShelfStore: ObservableObject {
    @Published private(set) var items: [ShelfItem] = []
    @Published private(set) var thumbnails: [String: NSImage] = [:]

    private let root: URL

    // Thumbnails are ~60pt on screen; generate at 2x so they stay sharp on Retina.
    private let thumbnailSize = CGSize(width: 128, height: 128)

    init() {
        let support = FileManager.default.urls(for: .applicationSupportDirectory,
                                               in: .userDomainMask)[0]
        root = support.appendingPathComponent("FetchClone/shelf", isDirectory: true)
        try? FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        load()
    }

    // MARK: - Contents

    // The shelf survives a restart: it's just whatever is on disk.
    private func load() {
        let fm = FileManager.default
        let dirs = (try? fm.contentsOfDirectory(at: root,
                                                includingPropertiesForKeys: [.creationDateKey],
                                                options: [.skipsHiddenFiles])) ?? []

        items = dirs.compactMap { dir -> ShelfItem? in
            guard let file = (try? fm.contentsOfDirectory(at: dir,
                                                          includingPropertiesForKeys: nil,
                                                          options: [.skipsHiddenFiles]))?.first
            else { return nil }
            let added = (try? dir.resourceValues(forKeys: [.creationDateKey]))?.creationDate
            return ShelfItem(id: dir.lastPathComponent, url: file, addedAt: added ?? .distantPast)
        }
        .sorted { $0.addedAt > $1.addedAt }

        items.forEach(loadThumbnail)
    }

    @discardableResult
    func add(_ source: URL) -> Bool {
        let fm = FileManager.default
        let id = UUID().uuidString
        let dir = root.appendingPathComponent(id, isDirectory: true)
        let dest = dir.appendingPathComponent(source.lastPathComponent)

        do {
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            try fm.copyItem(at: source, to: dest)
        } catch {
            try? fm.removeItem(at: dir)
            return false
        }

        let item = ShelfItem(id: id, url: dest, addedAt: Date())
        items.insert(item, at: 0)
        loadThumbnail(item)
        return true
    }

    func remove(_ item: ShelfItem) {
        try? FileManager.default.removeItem(at: item.url.deletingLastPathComponent())
        items.removeAll { $0.id == item.id }
        thumbnails[item.id] = nil
    }

    func clear() {
        items.forEach { try? FileManager.default.removeItem(at: $0.url.deletingLastPathComponent()) }
        items.removeAll()
        thumbnails.removeAll()
    }

    // MARK: - Thumbnails

    // QuickLook is what gives us the *contents* rather than a generic document icon: the
    // actual picture for a PNG, page one of a PDF, a poster frame for video, embedded
    // cover art for an MP3. It falls back to the file's icon on its own when it can't
    // render a preview, and we fall back again if the whole request fails.
    private func loadThumbnail(_ item: ShelfItem) {
        let request = QLThumbnailGenerator.Request(
            fileAt: item.url,
            size: thumbnailSize,
            scale: NSScreen.main?.backingScaleFactor ?? 2,
            representationTypes: .all
        )

        QLThumbnailGenerator.shared.generateBestRepresentation(for: request) { [weak self] rep, _ in
            let image = rep?.nsImage ?? NSWorkspace.shared.icon(forFile: item.url.path)
            Task { @MainActor in
                guard let self = self, self.items.contains(item) else { return }
                self.thumbnails[item.id] = image
            }
        }
    }
}
