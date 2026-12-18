import AppKit
import CTRLSeeCore
import ImageIO

/// What was found on the pasteboard, in priority order.
enum Capture {
    case text(String)
    case image(png: Data, width: Int, height: Int)
    case files([URL])
    case design(snapshot: PasteboardSnapshot, key: String, previewPNG: Data?)
}

enum PasteboardReader {
    static let maxImageBytes = 25 * 1024 * 1024
    static let maxSnapshotBytes = 20 * 1024 * 1024
    static let svgType = NSPasteboard.PasteboardType("public.svg-image")

    static func read(_ pb: NSPasteboard) -> Capture? {
        // 1. Files copied in Finder (images, videos, documents, folders).
        let fileOptions: [NSPasteboard.ReadingOptionKey: Any] = [.urlReadingFileURLsOnly: true]
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: fileOptions) as? [URL], !urls.isEmpty {
            return .files(urls)
        }

        // 2. Figma layers: keep every representation so they paste back into Figma.
        if let html = pb.string(forType: .html),
           VectorDetector.isFigmaClipboardHTML(html),
           let snapshot = snapshot(of: pb) {
            let key = "design:" + sha256Hex(Data(html.utf8))
            return .design(snapshot: snapshot, key: key, previewPNG: image(from: pb)?.png)
        }

        // 3. SVG offered as its own pasteboard type.
        if let data = pb.data(forType: svgType), let svg = String(data: data, encoding: .utf8) {
            return .text(svg)
        }

        let string = pb.string(forType: .string)
        let picture = image(from: pb)

        // 4. An image wins when there is no text, or only a URL
        //    (browsers add the page URL when you "Copy Image").
        if let picture, string == nil || isSingleURL(string ?? "") {
            return .image(png: picture.png, width: picture.width, height: picture.height)
        }

        // 5. Plain text (SVG source is classified later by ClipHistory).
        if let string { return .text(string) }
        return nil
    }

    // MARK: - Helpers

    private static func isSingleURL(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.contains(where: \.isWhitespace),
              let url = URL(string: trimmed), let scheme = url.scheme else { return false }
        return scheme == "http" || scheme == "https"
    }

    /// The pasteboard image as PNG data plus its pixel size. Nil if there is none or it is too big.
    private static func image(from pb: NSPasteboard) -> (png: Data, width: Int, height: Int)? {
        var png = pb.data(forType: .png)
        if png == nil {
            let other = pb.data(forType: .tiff) ?? pb.data(forType: NSPasteboard.PasteboardType("public.jpeg"))
            if let other, let rep = NSBitmapImageRep(data: other) {
                png = rep.representation(using: .png, properties: [:])
            }
        }
        guard let png, png.count <= maxImageBytes, let size = ImageTools.pixelSize(of: png) else { return nil }
        return (png, size.width, size.height)
    }

    private static func snapshot(of pb: NSPasteboard) -> PasteboardSnapshot? {
        var items: [[String: Data]] = []
        for item in pb.pasteboardItems ?? [] {
            var entry: [String: Data] = [:]
            for type in item.types where !type.rawValue.hasPrefix("dyn.") {
                if let data = item.data(forType: type) { entry[type.rawValue] = data }
            }
            if !entry.isEmpty { items.append(entry) }
        }
        let snapshot = PasteboardSnapshot(items: items)
        guard !items.isEmpty, snapshot.byteCount <= maxSnapshotBytes else { return nil }
        return snapshot
    }
}

enum ImageTools {
    static func pixelSize(of data: Data) -> (width: Int, height: Int)? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = props[kCGImagePropertyPixelWidth] as? Int,
              let height = props[kCGImagePropertyPixelHeight] as? Int else { return nil }
        return (width, height)
    }

    /// A small PNG preview so the popup never decodes full-size images.
    static func thumbnailPNG(from data: Data, maxPixel: Int = 480) -> Data? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        return NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])
    }
}
