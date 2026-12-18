import Foundation

/// Pure clipboard-history logic (no AppKit), so it can be unit tested.
///
/// The "smart" part: copying the same text repeatedly bumps its `copyCount`.
/// Anything copied `frequentThreshold` or more times is surfaced in a
/// "Frequent" section automatically, with no manual pinning needed.
public struct ClipHistory: Codable, Equatable {
    public private(set) var items: [ClipItem] = []

    public var maxUnpinned = 500
    public var frequentThreshold = 3
    public var frequentLimit = 5
    public var maxTextLength = 100_000

    public init(items: [ClipItem] = []) {
        self.items = items
    }

    enum CodingKeys: String, CodingKey { case items }

    // MARK: - Recording

    /// Records a copy. Returns false if the text was ignored (empty, too long, or sensitive).
    @discardableResult
    public mutating func record(_ rawText: String, sourceApp: String? = nil, now: Date = Date()) -> Bool {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= maxTextLength else { return false }
        guard !SensitiveFilter.looksSensitive(text) else { return false }

        if let index = items.firstIndex(where: { $0.text == text }) {
            items[index].copyCount += 1
            items[index].lastCopiedAt = now
            if let sourceApp { items[index].sourceApp = sourceApp }
        } else {
            items.append(ClipItem(text: text, createdAt: now, lastCopiedAt: now, sourceApp: sourceApp))
            trimOldest()
        }
        return true
    }

    private mutating func trimOldest() {
        let unpinned = items.filter { !$0.pinned }
        guard unpinned.count > maxUnpinned else { return }
        let overflow = unpinned.count - maxUnpinned
        let doomed = Set(unpinned.sorted { $0.lastCopiedAt < $1.lastCopiedAt }.prefix(overflow).map(\.id))
        items.removeAll { doomed.contains($0.id) }
    }

    // MARK: - Editing

    public mutating func togglePin(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].pinned.toggle()
    }

    public mutating func remove(_ id: UUID) {
        items.removeAll { $0.id == id }
    }

    /// Clears everything except pinned items.
    public mutating func clearUnpinned() {
        items.removeAll { !$0.pinned }
    }

    // MARK: - Views

    public var pinned: [ClipItem] {
        items.filter(\.pinned).sorted { $0.lastCopiedAt > $1.lastCopiedAt }
    }

    public var frequent: [ClipItem] {
        let candidates = items.filter { !$0.pinned && $0.copyCount >= frequentThreshold }
        let sorted = candidates.sorted {
            if $0.copyCount != $1.copyCount { return $0.copyCount > $1.copyCount }
            return $0.lastCopiedAt > $1.lastCopiedAt
        }
        return Array(sorted.prefix(frequentLimit))
    }

    /// Recent items, excluding ones already shown as pinned or frequent.
    public var recent: [ClipItem] {
        let hidden = Set(pinned.map(\.id)).union(frequent.map(\.id))
        return items
            .filter { !hidden.contains($0.id) }
            .sorted { $0.lastCopiedAt > $1.lastCopiedAt }
    }

    /// Flat search results: pinned first, then most recent. Case- and diacritic-insensitive.
    public func search(_ query: String) -> [ClipItem] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return [] }
        let matches = items.filter {
            $0.text.range(of: needle, options: [.caseInsensitive, .diacriticInsensitive]) != nil
        }
        return matches.sorted {
            if $0.pinned != $1.pinned { return $0.pinned }
            return $0.lastCopiedAt > $1.lastCopiedAt
        }
    }
}
