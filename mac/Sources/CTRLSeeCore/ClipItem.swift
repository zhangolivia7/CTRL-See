import Foundation

public enum ClipKind: String, Codable, CaseIterable {
    case text
    case image
    /// Files or folders copied in Finder. Stored as references, not copies.
    case files
    /// SVG source copied as text (Figma's "Copy as SVG", icon sites, editors).
    case vector
    /// A full pasteboard snapshot, e.g. Figma layers, so it can be pasted back faithfully.
    case design

    /// Kinds that are stored as plain text and share the text history limit.
    public var isTextLike: Bool { self == .text || self == .vector }
}

/// One saved clipboard entry. Copying the same content again bumps `copyCount`
/// instead of creating a duplicate, which is what powers the "Frequent" section.
public struct ClipItem: Codable, Identifiable, Equatable {
    public let id: UUID
    public var kind: ClipKind
    /// Identity used to detect repeat copies (the text itself, or a content hash).
    public var key: String
    /// Text content, or searchable names for non-text items.
    public var text: String
    /// Title shown for non-text items ("Image", a file name, "Figma layers").
    public var label: String?
    /// Secondary line ("1920×1080 · 340 KB", "Video · 2.1 GB").
    public var detail: String?
    /// File name in the blob store holding the payload (image PNG, pasteboard snapshot).
    public var blob: String?
    /// File name in the blob store holding a preview thumbnail.
    public var thumb: String?
    /// Original paths for `.files` items.
    public var paths: [String]?
    public var createdAt: Date
    public var lastCopiedAt: Date
    public var copyCount: Int
    public var pinned: Bool
    public var sourceApp: String?
    /// Disk space used by this item's blob and thumbnail (0 for text and file references).
    public var bytes: Int
    /// Set for clips that might be secrets: they are removed at this time unless pinned.
    public var expiresAt: Date?

    /// True while this clip is treated as a possible secret (masked, and about to expire).
    public var isSecret: Bool { expiresAt != nil }

    public init(
        id: UUID = UUID(),
        kind: ClipKind = .text,
        key: String? = nil,
        text: String = "",
        label: String? = nil,
        detail: String? = nil,
        blob: String? = nil,
        thumb: String? = nil,
        paths: [String]? = nil,
        createdAt: Date = Date(),
        lastCopiedAt: Date = Date(),
        copyCount: Int = 1,
        pinned: Bool = false,
        sourceApp: String? = nil,
        bytes: Int = 0,
        expiresAt: Date? = nil
    ) {
        self.id = id
        self.kind = kind
        self.key = key ?? text
        self.text = text
        self.label = label
        self.detail = detail
        self.blob = blob
        self.thumb = thumb
        self.paths = paths
        self.createdAt = createdAt
        self.lastCopiedAt = lastCopiedAt
        self.copyCount = copyCount
        self.pinned = pinned
        self.sourceApp = sourceApp
        self.bytes = bytes
        self.expiresAt = expiresAt
    }

    enum CodingKeys: String, CodingKey {
        case id, kind, key, text, label, detail, blob, thumb, paths
        case createdAt, lastCopiedAt, copyCount, pinned, sourceApp, bytes, expiresAt
    }

    /// Decodes history saved by the first version, which only had text items.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        kind = try c.decodeIfPresent(ClipKind.self, forKey: .kind) ?? .text
        text = try c.decodeIfPresent(String.self, forKey: .text) ?? ""
        key = try c.decodeIfPresent(String.self, forKey: .key) ?? text
        label = try c.decodeIfPresent(String.self, forKey: .label)
        detail = try c.decodeIfPresent(String.self, forKey: .detail)
        blob = try c.decodeIfPresent(String.self, forKey: .blob)
        thumb = try c.decodeIfPresent(String.self, forKey: .thumb)
        paths = try c.decodeIfPresent([String].self, forKey: .paths)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        lastCopiedAt = try c.decode(Date.self, forKey: .lastCopiedAt)
        copyCount = try c.decodeIfPresent(Int.self, forKey: .copyCount) ?? 1
        pinned = try c.decodeIfPresent(Bool.self, forKey: .pinned) ?? false
        sourceApp = try c.decodeIfPresent(String.self, forKey: .sourceApp)
        bytes = try c.decodeIfPresent(Int.self, forKey: .bytes) ?? 0
        expiresAt = try c.decodeIfPresent(Date.self, forKey: .expiresAt)
    }
}
