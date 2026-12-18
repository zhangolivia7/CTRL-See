import Foundation

/// One saved clipboard entry. Copying the same text again bumps `copyCount`
/// instead of creating a duplicate, which is what powers the "Frequent" section.
public struct ClipItem: Codable, Identifiable, Equatable {
    public let id: UUID
    public var text: String
    public var createdAt: Date
    public var lastCopiedAt: Date
    public var copyCount: Int
    public var pinned: Bool
    public var sourceApp: String?

    public init(
        id: UUID = UUID(),
        text: String,
        createdAt: Date = Date(),
        lastCopiedAt: Date = Date(),
        copyCount: Int = 1,
        pinned: Bool = false,
        sourceApp: String? = nil
    ) {
        self.id = id
        self.text = text
        self.createdAt = createdAt
        self.lastCopiedAt = lastCopiedAt
        self.copyCount = copyCount
        self.pinned = pinned
        self.sourceApp = sourceApp
    }
}
