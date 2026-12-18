import CryptoKit
import Foundation

/// SHA-256 as lowercase hex, used to recognize repeat copies of the same image.
public func sha256Hex(_ data: Data) -> String {
    SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
}

/// Stores binary payloads (images, thumbnails, snapshots) as files in one
/// dedicated folder. Files are owner-only because they may contain private content.
public final class BlobStore {
    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
        try? FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
    }

    /// Writes data and returns the new file's name.
    public func write(_ data: Data, ext: String) throws -> String {
        let name = "\(UUID().uuidString).\(ext)"
        let url = directory.appendingPathComponent(name)
        try data.write(to: url, options: .atomic)
        try? FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
        return name
    }

    public func url(for name: String) -> URL {
        directory.appendingPathComponent(name)
    }

    public func read(_ name: String) -> Data? {
        try? Data(contentsOf: url(for: name))
    }

    public func size(of name: String) -> Int {
        let attrs = try? FileManager.default.attributesOfItem(atPath: url(for: name).path)
        return (attrs?[.size] as? Int) ?? 0
    }

    /// Deletes every file in this folder that is not in `names`.
    /// Only ever call this on the dedicated blob folder.
    public func prune(keeping names: Set<String>) {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(atPath: directory.path) else { return }
        for file in files where !names.contains(file) {
            try? fm.removeItem(at: directory.appendingPathComponent(file))
        }
    }
}

/// Every representation of what was on the pasteboard, so rich content such as
/// Figma layers can be put back exactly as it was copied.
public struct PasteboardSnapshot: Codable, Equatable {
    public var items: [[String: Data]]

    public init(items: [[String: Data]]) {
        self.items = items
    }

    public var byteCount: Int {
        items.reduce(0) { $0 + $1.values.reduce(0) { $0 + $1.count } }
    }

    public func encoded() throws -> Data {
        try PropertyListEncoder().encode(self)
    }

    public static func decode(_ data: Data) throws -> PasteboardSnapshot {
        try PropertyListDecoder().decode(PasteboardSnapshot.self, from: data)
    }
}
