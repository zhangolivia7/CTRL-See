import AppKit
import CTRLSeeCore
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: ClipStore
    @State private var query = ""
    @State private var copiedID: UUID?

    private var history: ClipHistory { store.history }

    var body: some View {
        VStack(spacing: 0) {
            header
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

    @ViewBuilder
    private var list: some View {
        let searching = !query.trimmingCharacters(in: .whitespaces).isEmpty
        let results = history.search(query)

        if history.items.isEmpty {
            emptyState(title: "Nothing copied yet", detail: "Copy some text and it will show up here.")
        } else if searching && results.isEmpty {
            emptyState(title: "No matches", detail: "Nothing in your history matches “\(query)”.")
        } else {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4, pinnedViews: []) {
                    if searching {
                        rows(results)
                    } else {
                        section("Pinned", systemImage: "pin.fill", items: history.pinned)
                        section("Frequent", systemImage: "arrow.triangle.2.circlepath", items: history.frequent)
                        section("Recent", systemImage: "clock", items: history.recent)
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
            ClipRow(item: item, justCopied: copiedID == item.id) {
                store.copy(item)
                copiedID = item.id
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) {
                    if copiedID == item.id { copiedID = nil }
                }
            }
        }
    }

    private func emptyState(title: String, detail: String) -> some View {
        VStack(spacing: 6) {
            Spacer()
            Text(title).font(.headline)
            Text(detail).font(.callout).foregroundStyle(.secondary)
            Spacer()
        }
        .frame(maxWidth: .infinity)
        .padding()
    }

    private var footer: some View {
        HStack {
            Button("Clear history") { store.clearUnpinned() }
                .disabled(history.items.allSatisfy(\.pinned))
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

private struct ClipRow: View {
    @EnvironmentObject private var store: ClipStore
    let item: ClipItem
    let justCopied: Bool
    let onCopy: () -> Void

    @State private var hovering = false

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 3) {
                Text(item.text)
                    .lineLimit(3)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                HStack(spacing: 6) {
                    if justCopied {
                        Text("Copied!").foregroundStyle(.green)
                    } else {
                        if let app = item.sourceApp { Text(app) }
                        Text(item.lastCopiedAt, style: .relative)
                        if item.copyCount > 1 { Text("×\(item.copyCount)") }
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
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
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(hovering ? Color.primary.opacity(0.08) : Color.primary.opacity(0.04))
        )
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .onTapGesture(perform: onCopy)
    }
}
