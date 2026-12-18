import Foundation

/// Recognizes design/vector content on the clipboard.
public enum VectorDetector {
    /// True when the text is a complete SVG document (what Figma's "Copy as SVG" produces).
    public static func looksLikeSVG(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let head = trimmed.prefix(512).lowercased()
        let startsLikeSVG = head.hasPrefix("<svg")
            || head.hasPrefix("<!doctype svg")
            || (head.hasPrefix("<?xml") && head.contains("<svg"))
        guard startsLikeSVG else { return false }
        return trimmed.suffix(16).lowercased().contains("</svg>")
    }

    /// True for the HTML payload Figma puts on the pasteboard when you copy layers.
    /// Figma embeds its scene data in HTML comments marked `(figmeta)` and `(figma)`.
    public static func isFigmaClipboardHTML(_ html: String) -> Bool {
        html.contains("(figmeta)") || html.contains("(figma)")
    }
}
