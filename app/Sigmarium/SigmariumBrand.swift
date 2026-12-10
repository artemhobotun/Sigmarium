import AppKit
import SwiftUI

enum SigmariumBrand {
    static let displayName = "Sigmārium"

    @MainActor static func menuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 18, height: 16), flipped: true) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setFillColor(gray: 0, alpha: 1)
            context.addPath(SigmariumMark().path(in: rect).cgPath)
            context.fillPath()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = displayName
        return image
    }
}

struct SigmariumMark: Shape {
    private static let points: [CGPoint] = [
        CGPoint(x: 98, y: 10), CGPoint(x: 7, y: 10), CGPoint(x: 7, y: 24),
        CGPoint(x: 36, y: 50), CGPoint(x: 7, y: 76), CGPoint(x: 7, y: 90),
        CGPoint(x: 85, y: 90), CGPoint(x: 98, y: 72), CGPoint(x: 36, y: 72),
        CGPoint(x: 62, y: 50), CGPoint(x: 36, y: 28), CGPoint(x: 85, y: 28),
    ]

    func path(in rect: CGRect) -> Path {
        let size = min(rect.width, rect.height)
        let origin = CGPoint(x: rect.midX - size / 2, y: rect.midY - size / 2)
        let points = Self.points.map {
            CGPoint(x: origin.x + $0.x * size / 100, y: origin.y + $0.y * size / 100)
        }
        var shape = Path()
        shape.addLines(points)
        shape.closeSubpath()
        return shape
    }
}
