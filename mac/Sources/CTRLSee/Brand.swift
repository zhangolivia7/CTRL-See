import AppKit
import SwiftUI

/// Colors from the Figma "brutalist" iteration.
enum Brand {
    static let ink = Color(hex: 0x191B18)
    static let paper = Color(hex: 0xF9F8F3)
    static let orange = Color(hex: 0xFC6039)
    static let field = Color(hex: 0xEFEFE7)
    static let row = Color(hex: 0xFFFEFA)
    static let rowActive = Color(hex: 0xF0EFE8)
    static let rowBorder = Color(hex: 0xD4D5CB)
    static let chip = Color(hex: 0xE4E5DC)
    static let thumb = Color(hex: 0xEEEEE6)
    static let thumbBorder = Color(hex: 0xC4C5BB)
    static let muted = Color(hex: 0x505050)
    static let warning = Color(hex: 0xFFB499)
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// The CtrlSee mark: a back card plus a front card with a return arrow.
/// Drawn on the same 28×28 grid as the Figma SVG, so it scales exactly.
struct ReturnMark: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 28
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * s, y: rect.minY + y * s)
        }
        var path = Path()

        // Back card (the Figma file draws this at 64% opacity; see ReturnMarkView).
        path.move(to: p(8, 7))
        path.addArc(tangent1End: p(8, 3), tangent2End: p(25, 3), radius: 2.5 * s)
        path.addArc(tangent1End: p(25, 3), tangent2End: p(25, 20), radius: 2.5 * s)
        path.addArc(tangent1End: p(25, 20), tangent2End: p(21, 20), radius: 2.5 * s)
        path.addLine(to: p(21, 20))
        return path
    }
}

private struct ReturnMarkFront: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 28
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * s, y: rect.minY + y * s)
        }
        var path = Path()
        path.addRoundedRect(
            in: CGRect(x: rect.minX + 3 * s, y: rect.minY + 8 * s, width: 17 * s, height: 17 * s),
            cornerSize: CGSize(width: 3.5 * s, height: 3.5 * s)
        )
        // Return arrow.
        path.move(to: p(15, 13))
        path.addArc(tangent1End: p(15, 17), tangent2End: p(8, 17), radius: 2 * s)
        path.addLine(to: p(8, 17))
        path.move(to: p(10, 15))
        path.addLine(to: p(8, 17))
        path.addLine(to: p(10, 19))
        return path
    }
}

struct ReturnMarkView: View {
    var size: CGFloat
    var color: Color = .primary

    var body: some View {
        let line = StrokeStyle(lineWidth: size / 14, lineCap: .round, lineJoin: .round)
        ZStack {
            ReturnMark().stroke(color.opacity(0.64), style: line)
            ReturnMarkFront().stroke(color, style: line)
        }
        .frame(width: size, height: size)
    }
}

/// Menu bar glyph as a template image, so macOS tints it for light, dark and
/// highlighted menu bars.
@MainActor
enum MenuBarGlyph {
    static let image: NSImage = {
        let renderer = ImageRenderer(content: ReturnMarkView(size: 18, color: .black))
        renderer.scale = 2
        let image = renderer.nsImage ?? NSImage(systemSymbolName: "doc.on.clipboard", accessibilityDescription: nil)!
        image.isTemplate = true
        return image
    }()
}
