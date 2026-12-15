import AppKit
import CoreImage
import ImageIO
import SwiftUI
import UniformTypeIdentifiers

struct TileBadge: View {
    let provider: String
    let profile: String
    let icon: TileIcon

    private var fallback: (symbol: String, color: Color) {
        switch provider {
        case "claude": return ("sparkle", profile == "claude-main" ? .orange : .green)
        case "codex":
            switch profile {
            case "codex-main": return ("terminal", .indigo)
            case "codex-2": return ("chevron.left.forwardslash.chevron.right", .blue)
            default: return ("terminal", .purple)
            }
        case "lovable": return ("heart.fill", .pink)
        default: return ("arrow.up.right", .cyan)
        }
    }

    var body: some View {
        let color = icon.tint?.color ?? fallback.color
        Group {
            if let png = icon.imagePNG, let image = NSImage(data: png) {
                Image(nsImage: image).resizable().scaledToFit()
            } else if icon.symbol == nil,
                      let image = TileArtwork.logo(provider: provider, profile: profile, tint: icon.tint) {
                Image(nsImage: image).resizable().interpolation(.high)
            } else {
                Image(systemName: icon.symbol?.systemName ?? fallback.symbol)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(color)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(color.opacity(0.14))
            }
        }
        .frame(width: 22, height: 22)
        .clipShape(RoundedRectangle(cornerRadius: 5))
    }
}

@MainActor
enum TileArtwork {
    private static let cache = NSCache<NSString, NSImage>()
    private static let context = CIContext()
    private static let appIDs = [
        "claude": ["com.anthropic.claudefordesktop"],
        "codex": ["com.openai.codex", "com.openai.chat"],
        "antigravity": ["com.google.antigravity"],
    ]
    private static let codexAssets = [
        "codex-main": "icon-codex-light", "codex-2": "icon-chatgpt", "codex-3": "icon-space-light",
    ]

    static func logo(provider: String, profile: String, tint: TileIcon.Tint?) -> NSImage? {
        let originalsKey = (provider + "/" + profile) as NSString
        let previewKey = (provider + "/" + profile + "/" + (tint?.rawValue ?? "")) as NSString
        if let image = cache.object(forKey: previewKey) { return image }
        guard let original = cache.object(forKey: originalsKey) ?? loadLogo(provider: provider, profile: profile)
        else { return nil }
        cache.setObject(original, forKey: originalsKey)
        guard let tint else { return original }
        guard let image = recolor(original, tint: tint) else { return original }
        cache.setObject(image, forKey: previewKey)
        return image
    }

    static func recolor(_ original: NSImage, tint: TileIcon.Tint) -> NSImage? {
        guard let rgb = NSColor(tint.color).usingColorSpace(.deviceRGB),
              let cg = original.cgImage(forProposedRect: nil, context: nil, hints: nil)
        else { return nil }
        let scale = min(1, 96 / CGFloat(max(cg.width, cg.height)))
        let input = CIImage(cgImage: cg).transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let output = input.applyingFilter("CIColorMonochrome", parameters: [kCIInputColorKey: CIColor(cgColor: rgb.cgColor)])
        guard let tinted = context.createCGImage(output, from: input.extent) else { return nil }
        return NSImage(cgImage: tinted, size: NSSize(width: tinted.width, height: tinted.height))
    }

    private static func loadLogo(provider: String, profile: String) -> NSImage? {
        if profile != provider, let image = bundledLogo(profile) { return image }
        let workspace = NSWorkspace.shared
        let app = appIDs[provider]?.lazy.compactMap({ workspace.urlForApplication(withBundleIdentifier: $0) }).first
        if let app, provider == "codex", let name = codexAssets[profile],
           let url = Bundle(url: app)?.url(forResource: name, withExtension: "png"),
           let image = NSImage(contentsOf: url) { return image }
        return bundledLogo(provider) ?? app.map { workspace.icon(forFile: $0.path) }
    }

    private static func bundledLogo(_ name: String) -> NSImage? {
        Bundle.main.url(forResource: "logo-" + name, withExtension: "png").flatMap(NSImage.init(contentsOf:))
    }

    static func importImage(at url: URL) -> Data? {
        guard let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize, size <= 20 * 1024 * 1024,
              let source = CGImageSourceCreateWithURL(url as CFURL, [kCGImageSourceShouldCache: false] as CFDictionary),
              let thumbnail = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 96,
              ] as CFDictionary) else { return nil }
        return NSBitmapImageRep(cgImage: thumbnail).representation(using: .png, properties: [:])
    }
}
