import AppKit
import SwiftUI

/// Name, icon and card color for the app a clip came from.
@MainActor
final class AppInfo {
    struct Info {
        let name: String
        let icon: NSImage?
        let color: Color
    }

    static let shared = AppInfo()
    private var cache: [String: Info] = [:]
    private let unknown = Info(name: "Unknown app", icon: nil, color: Color(white: 0.35))

    func info(for bundleID: String?) -> Info {
        guard let bundleID else { return unknown }
        if let cached = cache[bundleID] { return cached }
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
            cache[bundleID] = unknown
            return unknown
        }
        let icon = NSWorkspace.shared.icon(forFile: url.path)
        let name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
        let info = Info(name: name, icon: icon, color: Self.cardColor(from: icon))
        cache[bundleID] = info
        return info
    }

    /// Average color of the icon, made a bit richer so white text stays readable.
    private static func cardColor(from icon: NSImage) -> Color {
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 1, pixelsHigh: 1, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 4, bitsPerPixel: 32
        ) else { return Color(white: 0.35) }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSGraphicsContext.current?.imageInterpolation = .high
        icon.draw(in: NSRect(x: 0, y: 0, width: 1, height: 1))
        NSGraphicsContext.restoreGraphicsState()
        guard let average = rep.colorAt(x: 0, y: 0)?.usingColorSpace(.deviceRGB) else { return Color(white: 0.35) }
        let saturation = average.saturationComponent < 0.12 ? average.saturationComponent : max(average.saturationComponent, 0.5)
        let brightness = min(max(average.brightnessComponent, 0.38), 0.62)
        return Color(hue: average.hueComponent, saturation: saturation, brightness: brightness)
    }
}
