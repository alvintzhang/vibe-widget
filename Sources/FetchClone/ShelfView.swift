import SwiftUI
import UniformTypeIdentifiers

// The Shelf page: a row of parked files you can drag in and drag back out.
struct ShelfView: View {
    @EnvironmentObject var shelf: ShelfStore
    let contentHeight: CGFloat

    @State private var targeted = false

    private var tileHeight: CGFloat { contentHeight - 4 }
    private var thumbSide: CGFloat { min(tileHeight - 26, 62) }

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    Color.white.opacity(targeted ? 0.55 : 0.12),
                    style: StrokeStyle(lineWidth: 1, dash: shelf.items.isEmpty ? [4, 3] : [])
                )
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.white.opacity(targeted ? 0.08 : 0))
                )

            if shelf.items.isEmpty {
                empty
            } else {
                tiles
            }
        }
        .animation(.easeOut(duration: 0.15), value: targeted)
        .onDrop(of: [.fileURL], isTargeted: $targeted) { providers in
            ShelfDrop.accept(providers, into: shelf)
        }
    }

    private var empty: some View {
        VStack(spacing: 3) {
            Image(systemName: "tray.and.arrow.down")
                .font(.system(size: 17, weight: .light))
                .foregroundColor(.white.opacity(0.35))
            Text("Drop files here")
                .font(.system(size: 11, weight: .medium))
                .foregroundColor(.white.opacity(0.45))
            Text("Drag them back out any time")
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.25))
        }
    }

    private var tiles: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(shelf.items) { item in
                    ShelfTile(item: item,
                              image: shelf.thumbnails[item.id],
                              thumbSide: thumbSide)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: tileHeight)
        }
        .padding(.vertical, 2)
    }
}

// MARK: - Tile

private struct ShelfTile: View {
    @EnvironmentObject var shelf: ShelfStore
    let item: ShelfItem
    let image: NSImage?
    let thumbSide: CGFloat

    @State private var hovering = false

    var body: some View {
        VStack(spacing: 4) {
            thumbnail
            Text(item.name)
                .font(.system(size: 9))
                .foregroundColor(.white.opacity(0.6))
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .truncationMode(.middle)
                .frame(width: thumbSide + 12)
        }
        .frame(width: thumbSide + 12)
        .onHover { hovering = $0 }
        .help(item.name)
        // Dragging out hands over the real file, so Finder, Mail, or an upload field
        // all get a normal file — not a copy with a mangled name.
        .onDrag { NSItemProvider(contentsOf: item.url) ?? NSItemProvider() }
    }

    private var thumbnail: some View {
        ZStack(alignment: .topTrailing) {
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(Color.white.opacity(0.07))
                .frame(width: thumbSide, height: thumbSide)
                .overlay(
                    Group {
                        if let image = image {
                            Image(nsImage: image)
                                .resizable()
                                .aspectRatio(contentMode: .fit)
                                .padding(3)
                        } else {
                            ProgressView()
                                .controlSize(.small)
                                .opacity(0.5)
                        }
                    }
                )
                .clipShape(RoundedRectangle(cornerRadius: 7, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.1), lineWidth: 1)
                )

            if hovering {
                Button {
                    shelf.remove(item)
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .symbolRenderingMode(.palette)
                        .foregroundStyle(Color.white, Color.black.opacity(0.75))
                }
                .buttonStyle(.plain)
                .offset(x: 5, y: -5)
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.12), value: hovering)
    }
}

// MARK: - Drop plumbing

// Shared by the SwiftUI page and the AppKit catcher window over the notch, so a file
// lands in the same place however it arrived.
enum ShelfDrop {
    static let acceptedTypes: [NSPasteboard.PasteboardType] = [.fileURL]

    @discardableResult
    @MainActor
    static func accept(_ providers: [NSItemProvider], into shelf: ShelfStore) -> Bool {
        let fileProviders = providers.filter {
            $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier)
        }
        guard !fileProviders.isEmpty else { return false }

        for provider in fileProviders {
            provider.loadDataRepresentation(
                forTypeIdentifier: UTType.fileURL.identifier
            ) { data, _ in
                // The pasteboard hands over a URL encoded as bytes, not a path string.
                guard let data = data,
                      let url = URL(dataRepresentation: data, relativeTo: nil)
                else { return }
                Task { @MainActor in shelf.add(url) }
            }
        }
        return true
    }
}
