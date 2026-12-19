import Foundation

/// Pure clipboard-history logic (no AppKit), so it can be unit tested.
///
/// The "smart" part: copying the same thing repeatedly bumps its `copyCount`.
/// Anything copied `frequentThreshold` or more times is surfaced in a
/// "Frequent" section automatically, with no manual pinning needed.
public struct ClipHistory: Codable, Equatable {
    public private(set) var items: [ClipItem] = []

    /// Limit for unpinned text and vector items.
    public var maxUnpinned = 500
    /// Limit for unpinned images, files, and design snapshots (they are heavier).
    public var maxUnpinnedMedia = 50
    /// Cap on disk space used by unpinned images and snapshots. Oldest go first.
    public var maxUnpinnedBytes = 200 * 1024 * 1024
    /// How long a possible secret is kept before it disappears.
    public var expiry: TimeInterval = 120
    public var frequentThreshold = 3
    public var frequentLimit = 5
    public var maxTextLength = 100_000
    public var maxVectorLength = 1_000_000

    public init(items: [ClipItem] = []) {
        self.items = items
    }

    enum CodingKeys: String, CodingKey { case items }

    // MARK: - Recording

    /// Records copied text (SVG source is detected and stored as a vector).
    /// Returns false if the text was ignored (empty, too long, or sensitive).
    @discardableResult
    public mutating func record(_ rawText: String, sourceApp: String? = nil, now: Date = Date()) -> Bool {
        let text = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return false }
        let isVector = VectorDetector.looksLikeSVG(text)
        guard text.count <= (isVector ? maxVectorLength : maxTextLength) else { return false }
        guard !SensitiveFilter.looksSensitive(text) else { return false }

        let expiresAt = SensitiveFilter.looksBorderline(text) ? now.addingTimeInterval(expiry) : nil
        if bump(key: text, sourceApp: sourceApp, now: now) { return true }
        items.append(ClipItem(
            kind: isVector ? .vector : .text,
            text: text,
            label: isVector ? "SVG" : nil,
            createdAt: now,
            lastCopiedAt: now,
            sourceApp: sourceApp,
            expiresAt: expiresAt
        ))
        trimOldest()
        return true
    }

    /// Adds a prebuilt item (images, files, design snapshots).
    public mutating func add(_ item: ClipItem) {
        items.append(item)
        trimOldest()
    }

    /// If an item with this key exists, counts it as copied again and returns true.
    @discardableResult
    public mutating func bump(key: String, sourceApp: String? = nil, now: Date = Date()) -> Bool {
        guard let index = items.firstIndex(where: { $0.key == key }) else { return false }
        items[index].copyCount += 1
        items[index].lastCopiedAt = now
        if let sourceApp { items[index].sourceApp = sourceApp }
        if items[index].expiresAt != nil, !items[index].pinned {
            items[index].expiresAt = now.addingTimeInterval(expiry)
        }
        return true
    }

    /// Removes clips whose time is up. Returns true if anything was removed.
    @discardableResult
    public mutating func purgeExpired(now: Date = Date()) -> Bool {
        let before = items.count
        items.removeAll { !$0.pinned && ($0.expiresAt.map { $0 <= now } ?? false) }
        return items.count != before
    }

    public mutating func setThumb(_ name: String, for id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].thumb = name
    }

    private mutating func trimOldest() {
        trim(limit: maxUnpinned) { $0.kind.isTextLike }
        trim(limit: maxUnpinnedMedia) { !$0.kind.isTextLike }
        trimBytes()
    }

    /// Drops the oldest unpinned items until their blobs fit under `maxUnpinnedBytes`.
    /// The newest item is always kept, even if it alone is over the cap.
    public mutating func trimBytes() {
        var total = items.reduce(0) { $0 + ($1.pinned ? 0 : $1.bytes) }
        guard total > maxUnpinnedBytes else { return }
        let oldestFirst = items.filter { !$0.pinned && $0.bytes > 0 }.sorted { $0.lastCopiedAt < $1.lastCopiedAt }
        var doomed = Set<UUID>()
        for item in oldestFirst.dropLast() where total > maxUnpinnedBytes {
            doomed.insert(item.id)
            total -= item.bytes
        }
        items.removeAll { doomed.contains($0.id) }
    }

    /// Fills in sizes for items saved before sizes were tracked.
    public mutating func backfillBytes(_ size: (String) -> Int) {
        for i in items.indices where items[i].bytes == 0 {
            items[i].bytes = [items[i].blob, items[i].thumb].compactMap { $0 }.reduce(0) { $0 + size($1) }
        }
    }

    public var totalBytes: Int { items.reduce(0) { $0 + $1.bytes } }

    private mutating func trim(limit: Int, group: (ClipItem) -> Bool) {
        let unpinned = items.filter { !$0.pinned && group($0) }
        guard unpinned.count > limit else { return }
        let overflow = unpinned.count - limit
        let doomed = Set(unpinned.sorted { $0.lastCopiedAt < $1.lastCopiedAt }.prefix(overflow).map(\.id))
        items.removeAll { doomed.contains($0.id) }
    }

    // MARK: - Editing

    public mutating func togglePin(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].pinned.toggle()
        if items[index].pinned { items[index].expiresAt = nil }
    }

    /// "This isn't a secret": stop the expiry and show the clip normally.
    public mutating func keep(_ id: UUID) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].expiresAt = nil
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
        let candidates = items.filter { !$0.pinned && !$0.isSecret && $0.copyCount >= frequentThreshold }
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
    /// Matches the text, and for images/files/designs also the title (e.g. "image", a file name).
    public func search(_ query: String) -> [ClipItem] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !needle.isEmpty else { return [] }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        // Possible secrets are never searchable, so typing can't surface them.
        let matches = items.filter { !$0.isSecret }.filter {
            $0.text.range(of: needle, options: options) != nil
                || ($0.label?.range(of: needle, options: options) != nil)
        }
        return matches.sorted {
            if $0.pinned != $1.pinned { return $0.pinned }
            return $0.lastCopiedAt > $1.lastCopiedAt
        }
    }

    /// A copy of this history containing only the given kinds (for the filter bar).
    public func filtered(_ kinds: Set<ClipKind>) -> ClipHistory {
        var copy = self
        copy.items = items.filter { kinds.contains($0.kind) }
        return copy
    }

    /// Blob-store files that saved items still need. Everything else can be deleted.
    public var referencedBlobs: Set<String> {
        Set(items.flatMap { [$0.blob, $0.thumb].compactMap { $0 } })
    }
}
