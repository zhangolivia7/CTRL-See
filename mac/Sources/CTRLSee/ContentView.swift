import AppKit
import CTRLSeeCore
import SwiftUI

private enum KindFilter: String, CaseIterable, Identifiable {
    case all = "All types"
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

/// Heavy, tightly tracked type like the Figma design (which uses Inter/Manrope;
/// we stay on the system font so nothing needs to be bundled).
private func heavy(_ size: CGFloat, tracking: CGFloat = -0.055) -> Font {
    .system(size: size, weight: .heavy)
}

struct ContentView: View {
    @EnvironmentObject private var store: ClipStore
    @State private var query = ""
    @State private var filter: KindFilter = .all
    @State private var flash: Flash?

    private var history: ClipHistory {
        filter == .all ? store.history : store.history.filtered(filter.kinds)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle().fill(Brand.ink).frame(height: 1)
            list
            footer
        }
        .frame(width: 400, height: 580)
        .background(Brand.paper)
        .foregroundStyle(Brand.ink)
        .overlay(Rectangle().stroke(Brand.ink, lineWidth: 1))
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 12) {
            HStack(spacing: 10) {
                ReturnMarkView(size: 23, color: Brand.paper)
                    .frame(width: 36, height: 36)
                    .background(Brand.ink)
                Text("CtrlSee")
                    .font(heavy(29))
                    .tracking(-2.2)
                Spacer()
                Text("Clipboard history")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Brand.muted)
            }
            HStack(spacing: 6) {
                searchField
                filterMenu
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 16)
        .padding(.bottom, 12)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass").font(.system(size: 13, weight: .medium))
            TextField("Find a clip…", text: $query)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
            if !query.isEmpty {
                Button { query = "" } label: { Image(systemName: "xmark") }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 40)
        .background(Brand.field)
        .overlay(Rectangle().stroke(Brand.ink, lineWidth: 1))
    }

    private var filterMenu: some View {
        Menu {
            Picker("Filter by clip type", selection: $filter) {
                ForEach(KindFilter.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.inline)
        } label: {
            HStack(spacing: 6) {
                Text(filter.rawValue)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Image(systemName: "chevron.down").font(.system(size: 9, weight: .bold))
            }
            .padding(.horizontal, 10)
            .frame(height: 40)
            .background(Brand.paper)
            .overlay(Rectangle().stroke(Brand.ink, lineWidth: 1))
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .fixedSize()
    }

    // MARK: - List

    @ViewBuilder
    private var list: some View {
        let shown = history
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let results = shown.search(query)

        if store.history.items.isEmpty {
            emptyState(title: "Nothing copied yet", detail: "Copy some text, an image, or a file and it will show up here.")
        } else if shown.items.isEmpty {
            emptyState(title: "Nothing here yet", detail: "No \(filter.rawValue.lowercased()) in your history.")
        } else if searching && results.isEmpty {
            emptyState(title: "No matches", detail: "Nothing in your history matches “\(query)”.")
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if searching {
                        shelf("Results", systemImage: "magnifyingglass", count: results.count) { rows(results) }
                    } else {
                        if !shown.pinned.isEmpty {
                            shelf("Pinned", systemImage: "pin", count: shown.pinned.count) { rows(shown.pinned) }
                        }
                        if !shown.frequent.isEmpty { frequentShelf(Array(shown.frequent.prefix(2))) }
                        if !shown.recent.isEmpty {
                            shelf("Recent", systemImage: "clock", count: shown.recent.count) { rows(shown.recent) }
                        }
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            }
        }
    }

    private func shelf<Content: View>(
        _ title: String, systemImage: String, count: Int, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            VStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: systemImage).font(.system(size: 13, weight: .semibold))
                    Text(title).font(heavy(19)).tracking(-1)
                    Spacer()
                    Text("\(count) \(count == 1 ? "clip" : "clips")")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Brand.muted)
                }
                Rectangle().fill(Brand.ink).frame(height: 1)
            }
            VStack(spacing: 6) { content() }
        }
    }

    private func frequentShelf(_ items: [ClipItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 13, weight: .semibold))
                Text("Frequent").font(heavy(19)).tracking(-1)
            }
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                    FrequentCard(item: item, accent: index == 0) { copy(item) }
                }
            }
            .padding(.trailing, 2)
            .padding(.bottom, 2)
        }
    }

    private func rows(_ items: [ClipItem]) -> some View {
        ForEach(items) { item in
            ClipRow(item: item, flash: flash?.id == item.id ? flash : nil) { copy(item) }
        }
    }

    private func copy(_ item: ClipItem) {
        let current = Flash(id: item.id, ok: store.copy(item))
        flash = current
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            if flash == current { flash = nil }
        }
    }

    private func emptyState(title: String, detail: String) -> some View {
        VStack(spacing: 6) {
            Spacer()
            Text(title).font(heavy(19)).tracking(-1)
            Text(detail)
                .font(.system(size: 13))
                .foregroundStyle(Brand.muted)
                .multilineTextAlignment(.center)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 14) {
            Button("Clear history") { store.clearUnpinned() }
                .disabled(store.history.items.allSatisfy(\.pinned))
            Text("\(store.storageSummary) used")
                .opacity(0.6)
                .help("Disk space used by saved images and Figma layers")
            Spacer()
            Button {
                store.setLaunchAtLogin(!store.launchAtLogin)
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: store.launchAtLogin ? "checkmark.square.fill" : "square")
                    Text("Launch at login")
                }
            }
            Button("Quit") { NSApplication.shared.terminate(nil) }
        }
        .buttonStyle(.plain)
        .font(.system(size: 12, weight: .semibold))
        .padding(.horizontal, 14)
        .frame(height: 40)
        .background(Brand.ink)
        .foregroundStyle(Brand.paper)
    }
}

// MARK: - Frequent card

private struct FrequentCard: View {
    let item: ClipItem
    let accent: Bool
    let onCopy: () -> Void

    var body: some View {
        Button(action: onCopy) {
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(ClipPresentation.title(item))
                        .font(.system(size: 13, weight: .bold))
                        .lineLimit(1)
                    Text("\(item.copyCount) copies")
                        .font(.system(size: 12))
                        .foregroundStyle(Brand.muted)
                }
                .padding(.vertical, 8)
                .padding(.leading, 10)
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 36, height: 44)
            }
            .background(accent ? Brand.orange : Brand.chip)
            .overlay(Rectangle().stroke(Brand.ink, lineWidth: 1))
            .background(Brand.ink.offset(x: 2, y: 2))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Rows

enum ClipPresentation {
    static func title(_ item: ClipItem) -> String {
        switch item.kind {
        case .text:
            return item.text.replacingOccurrences(of: "\n", with: " ")
        case .vector: return item.label ?? "SVG"
        case .image: return item.label ?? "Image"
        case .files: return item.label ?? "File"
        case .design: return item.label ?? "Figma layers"
        }
    }

    static func symbol(_ kind: ClipKind) -> String {
        switch kind {
        case .text: return "textformat"
        case .image: return "photo"
        case .files: return "doc"
        case .vector: return "scribble.variable"
        case .design: return "square.on.square.dashed"
        }
    }
}

private struct ClipRow: View {
    @EnvironmentObject private var store: ClipStore
    let item: ClipItem
    let flash: Flash?
    let onCopy: () -> Void

    @State private var hovering = false
    @State private var expanded = false

    private var rich: Bool { item.kind == .image || item.kind == .vector || item.kind == .design }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                HStack(spacing: 10) {
                    thumb
                    VStack(alignment: .leading, spacing: 2) {
                        Text(ClipPresentation.title(item))
                            .font(.system(size: 13, weight: .bold))
                            .lineLimit(item.kind == .text ? 2 : 1)
                            .multilineTextAlignment(.leading)
                        metaLine
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture(perform: onCopy)

                controls
            }
            if expanded { preview.padding(.horizontal, 8).padding(.bottom, 8) }
        }
        .background(hovering ? Brand.rowActive : Brand.row)
        .overlay(Rectangle().stroke(hovering ? Brand.ink : Brand.rowBorder, lineWidth: 1))
        .overlay(alignment: .leading) {
            if hovering { Rectangle().fill(Brand.orange).frame(width: 3) }
        }
        .onHover { hovering = $0 }
    }

    // MARK: Thumbnail and preview

    private var thumbImage: NSImage? {
        switch item.kind {
        case .text: return nil
        case .image: return ImageCache.shared.blob(item.thumb ?? item.blob)
        case .vector: return ImageCache.shared.svg(for: item)
        case .design: return ImageCache.shared.blob(item.thumb)
        case .files:
            if let thumb = ImageCache.shared.blob(item.thumb) { return thumb }
            guard let path = item.paths?.first, FileManager.default.fileExists(atPath: path) else { return nil }
            return NSWorkspace.shared.icon(forFile: path)
        }
    }

    private var thumb: some View {
        Group {
            if let image = thumbImage {
                Image(nsImage: image)
                    .resizable()
                    .scaledToFit()
                    .padding(item.kind == .image ? 0 : 3)
            } else {
                Image(systemName: ClipPresentation.symbol(item.kind))
                    .font(.system(size: 15, weight: .medium))
            }
        }
        .frame(width: 45, height: 36)
        .clipped()
        .background(Brand.thumb)
        .overlay(Rectangle().stroke(Brand.thumbBorder, lineWidth: 1))
    }

    @ViewBuilder
    private var preview: some View {
        if let image = thumbImage {
            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: 118)
                .padding(item.kind == .image ? 0 : 8)
                .background(item.kind == .image ? Color.clear : Brand.thumb)
                .overlay(Rectangle().stroke(Brand.ink, lineWidth: 1))
        }
    }

    // MARK: Meta line and controls

    private var filesMissing: Bool {
        guard item.kind == .files else { return false }
        guard let paths = item.paths else { return true }
        return !paths.contains { FileManager.default.fileExists(atPath: $0) }
    }

    @ViewBuilder
    private var metaLine: some View {
        HStack(spacing: 4) {
            if let flash {
                Text(flash.ok ? "Copied!" : "Not available anymore")
                    .fontWeight(.bold)
                    .foregroundStyle(flash.ok ? Brand.orange : Color.red)
            } else if filesMissing {
                Text("File moved or deleted").foregroundStyle(Brand.orange)
            } else {
                if let detail = item.detail, item.kind == .files { Text(detail); dot }
                if let app = item.sourceApp { Text(app); dot }
                RelativeTimeText(date: item.lastCopiedAt)
                if item.copyCount > 1 { dot; Text("×\(item.copyCount)") }
            }
        }
        .font(.system(size: 12))
        .foregroundStyle(Brand.muted)
        .lineLimit(1)
    }

    private var dot: some View { Text("·") }

    @ViewBuilder
    private var controls: some View {
        HStack(spacing: 0) {
            if hovering {
                if item.kind == .files, !filesMissing {
                    iconButton("folder", help: "Show in Finder") {
                        let urls = (item.paths ?? []).map { URL(fileURLWithPath: $0) }
                        NSWorkspace.shared.activateFileViewerSelecting(urls)
                    }
                }
                iconButton("trash", help: "Delete") { store.remove(item) }
            }
            if hovering || item.pinned {
                iconButton(item.pinned ? "pin.fill" : "pin", help: item.pinned ? "Unpin" : "Pin") {
                    store.togglePin(item)
                }
            }
            if rich {
                iconButton(expanded ? "chevron.up" : "chevron.down", help: expanded ? "Hide preview" : "Show preview") {
                    expanded.toggle()
                }
            }
            Button(action: onCopy) {
                Image(systemName: "doc.on.doc")
                    .font(.system(size: 13, weight: .medium))
                    .frame(width: 36, height: 44)
                    .foregroundStyle(hovering ? Brand.paper : Brand.ink)
                    .background(hovering ? Brand.ink : Color.clear)
            }
            .buttonStyle(.plain)
            .help("Copy")
        }
        .padding(.trailing, 4)
    }

    private func iconButton(_ symbol: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .medium))
                .frame(width: 28, height: 44)
        }
        .buttonStyle(.plain)
        .help(help)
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
