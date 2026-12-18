import AppKit
import CTRLSeeCore
import SwiftUI

private enum KindFilter: String, CaseIterable, Identifiable {
    case all = "All"
    case text = "Text"
    case images = "Images"
    case files = "Files"
    case vector = "Vector"

    var id: String { rawValue }

    var kinds: Set<ClipKind> {
        switch self {
        case .all: return Set(ClipKind.allCases)
        case .text: return [.text]
        case .images: return [.image]
        case .files: return [.files]
        case .vector: return [.vector, .design]
        }
    }
}

private struct Flash: Equatable {
    let id: UUID
    let ok: Bool
}

struct ContentView: View {
    @EnvironmentObject private var store: ClipStore
    @State private var query = ""
    @State private var filter: KindFilter = .all
    @State private var flash: Flash?

    private var hasMedia: Bool { store.history.items.contains { $0.kind != .text } }

    private var history: ClipHistory {
        filter == .all ? store.history : store.history.filtered(filter.kinds)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            if hasMedia { filterBar }
            Divider()
            list
            Divider()
            footer
        }
        .frame(width: 380, height: 520)
    }

    // MARK: - Pieces

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField("Search your clipboard", text: $query)
                .textFieldStyle(.plain)
            if !query.isEmpty {
                Button { query = "" } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(10)
    }

    private var filterBar: some View {
        Picker("Show", selection: $filter) {
            ForEach(KindFilter.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var list: some View {
        let shown = history
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let results = shown.search(query)

        if store.history.items.isEmpty {
            emptyState(title: "Nothing copied yet", detail: "Copy some text, an image, or a file and it will show up here.")
        } else if shown.items.isEmpty {
            emptyState(title: "Nothing here yet", detail: "No \(filter.rawValue.lowercased()) items in your history.")
        } else if searching && results.isEmpty {
            emptyState(title: "No matches", detail: "Nothing in your history matches “\(query)”.")
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    if searching {
                        rows(results)
                    } else {
                        section("Pinned", systemImage: "pin.fill", items: shown.pinned)
                        section("Frequent", systemImage: "arrow.triangle.2.circlepath", items: shown.frequent)
                        section("Recent", systemImage: "clock", items: shown.recent)
                    }
                }
                .padding(8)
            }
        }
    }

    @ViewBuilder
    private func section(_ title: String, systemImage: String, items: [ClipItem]) -> some View {
        if !items.isEmpty {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.top, 6)
            rows(items)
        }
    }

    private func rows(_ items: [ClipItem]) -> some View {
        ForEach(items) { item in
            ClipRow(item: item, flash: flash?.id == item.id ? flash : nil) {
                let current = Flash(id: item.id, ok: store.copy(item))
                flash = current
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
                    if flash == current { flash = nil }
                }
            }
        }
    }

    private func emptyState(title: String, detail: String) -> some View {
        VStack(spacing: 6) {
            Spacer()
            Text(title).font(.headline)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding()
    }

    private var footer: some View {
        HStack {
            Button("Clear history") { store.clearUnpinned() }
                .disabled(store.history.items.allSatisfy(\.pinned))
            Spacer()
            Toggle("Launch at login", isOn: Binding(
                get: { store.launchAtLogin },
                set: { store.setLaunchAtLogin($0) }
            ))
            .toggleStyle(.checkbox)
            Spacer()
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
        .font(.callout)
        .padding(10)
    }
}

// MARK: - Rows

private struct ClipRow: View {
    @EnvironmentObject private var store: ClipStore
    let item: ClipItem
    let flash: Flash?
    let onCopy: () -> Void

    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                content
                metaLine
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            controls
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(hovering ? Color.primary.opacity(0.08) : Color.primary.opacity(0.04))
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(perform: onCopy)
    }

    // MARK: Content by kind

    @ViewBuilder
    private var content: some View {
        switch item.kind {
        case .text:
            Text(item.text)
                .lineLimit(3)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)

        case .vector:
            HStack(alignment: .top, spacing: 8) {
                preview(ImageCache.shared.svg(for: item), fallback: "scribble.variable")
                VStack(alignment: .leading, spacing: 2) {
                    Text("SVG").font(.callout.weight(.semibold))
                    Text(item.text)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
            }

        case .image:
            VStack(alignment: .leading, spacing: 4) {
                if let image = ImageCache.shared.blob(item.thumb ?? item.blob) {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: 110, alignment: .leading)
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                } else {
                    preview(nil, fallback: "photo")
                }
                titleAndDetail
            }

        case .files:
            HStack(alignment: .top, spacing: 8) {
                preview(fileImage, fallback: "doc")
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.label ?? "File").font(.callout.weight(.semibold)).lineLimit(2)
                    if filesMissing {
                        Text("File moved or deleted").font(.caption).foregroundStyle(.orange)
                    } else if let detail = item.detail {
                        Text(detail).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }

        case .design:
            HStack(alignment: .top, spacing: 8) {
                preview(ImageCache.shared.blob(item.thumb), fallback: "square.on.square.dashed")
                titleAndDetail
            }
        }
    }

    private var titleAndDetail: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(item.label ?? "Item").font(.callout.weight(.semibold))
            if let detail = item.detail {
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func preview(_ image: NSImage?, fallback symbol: String) -> some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().scaledToFit()
            } else {
                Image(systemName: symbol).font(.title2).foregroundStyle(.secondary)
            }
        }
        .frame(width: 48, height: 48)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.06)))
    }

    private var filesMissing: Bool {
        guard let paths = item.paths else { return true }
        return !paths.contains { FileManager.default.fileExists(atPath: $0) }
    }

    private var fileImage: NSImage? {
        if let thumb = ImageCache.shared.blob(item.thumb) { return thumb }
        guard let path = item.paths?.first, FileManager.default.fileExists(atPath: path) else { return nil }
        return NSWorkspace.shared.icon(forFile: path)
    }

    // MARK: Meta line and controls

    private var metaLine: some View {
        HStack(spacing: 6) {
            if let flash {
                Text(flash.ok ? "Copied!" : "Not available anymore")
                    .foregroundStyle(flash.ok ? Color.green : Color.red)
            } else {
                if let app = item.sourceApp { Text(app) }
                RelativeTimeText(date: item.lastCopiedAt)
                if item.copyCount > 1 { Text("×\(item.copyCount)") }
            }
        }
        .font(.caption2)
        .foregroundStyle(.secondary)
    }

    @ViewBuilder
    private var controls: some View {
        HStack(spacing: 6) {
            if hovering, item.kind == .files, !filesMissing {
                Button {
                    let urls = (item.paths ?? []).map { URL(fileURLWithPath: $0) }
                    NSWorkspace.shared.activateFileViewerSelecting(urls)
                } label: { Image(systemName: "folder") }
                    .help("Show in Finder")
            }
            if hovering || item.pinned {
                Button { store.togglePin(item) } label: {
                    Image(systemName: item.pinned ? "pin.fill" : "pin")
                }
                .help(item.pinned ? "Unpin" : "Pin")
            }
            if hovering {
                Button { store.remove(item) } label: { Image(systemName: "trash") }
                    .help("Delete")
            }
        }
        .buttonStyle(.plain)
    }
}

/// "just now", "12s ago", then whole minutes, hours, days. Seconds stop counting after a minute.
private struct RelativeTimeText: View {
    let date: Date

    var body: some View {
        // Tick every second only while the label still shows seconds.
        let young = Date().timeIntervalSince(date) < 90
        TimelineView(.periodic(from: .now, by: young ? 1 : 15)) { context in
            Text(RelativeTime.short(from: date, to: context.date))
        }
    }
}

/// Decoding images on every redraw would be slow, so keep them in memory.
@MainActor
final class ImageCache {
    static let shared = ImageCache()
    private let cache = NSCache<NSString, NSImage>()

    func blob(_ name: String?) -> NSImage? {
        guard let name else { return nil }
        let key = name as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let image = NSImage(contentsOf: ClipStore.shared.blobs.url(for: name)) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    func svg(for item: ClipItem) -> NSImage? {
        let key = "svg-\(item.id.uuidString)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        guard let image = NSImage(data: Data(item.text.utf8)), image.size.width > 0 else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}
