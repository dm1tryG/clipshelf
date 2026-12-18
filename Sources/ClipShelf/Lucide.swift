import AppKit
import SwiftUI

/// Lucide icons (ISC license), drawn from their SVG source.
@MainActor
enum Lucide: String {
    case clipboard, search, text, image, link, file, history, plus

    private var body: String {
        switch self {
        case .clipboard:
            #"<rect width="8" height="4" x="8" y="2" rx="1" ry="1"/><path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/>"#
        case .history:
            #"<path d="M3 12a9 9 0 1 0 9-9 9.75 9.75 0 0 0-6.74 2.74L3 8"/><path d="M3 3v5h5"/><path d="M12 7v5l4 2"/>"#
        case .plus:
            #"<path d="M5 12h14"/><path d="M12 5v14"/>"#
        case .search:
            #"<path d="m21 21-4.34-4.34"/><circle cx="11" cy="11" r="8"/>"#
        case .text:
            #"<polyline points="4 7 4 4 20 4 20 7"/><line x1="9" x2="15" y1="20" y2="20"/><line x1="12" x2="12" y1="4" y2="20"/>"#
        case .image:
            #"<rect width="18" height="18" x="3" y="3" rx="2" ry="2"/><circle cx="9" cy="9" r="2"/><path d="m21 15-3.086-3.086a2 2 0 0 0-2.828 0L6 21"/>"#
        case .link:
            #"<path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"/><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"/>"#
        case .file:
            #"<path d="M15 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V7Z"/><path d="M14 2v4a2 2 0 0 0 2 2h4"/>"#
        }
    }

    static func svg(_ icon: Lucide, color: String = "black") -> String {
        #"<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="\#(color)" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">\#(icon.body)</svg>"#
    }

    private static var cache: [Lucide: NSImage] = [:]

    /// A template image: takes the color of the text around it.
    static func image(_ icon: Lucide) -> NSImage {
        if let cached = cache[icon] { return cached.copy() as! NSImage }
        let image = NSImage(data: Data(svg(icon).utf8)) ?? NSImage()
        image.isTemplate = true
        cache[icon] = image
        return image.copy() as! NSImage
    }
}

struct LucideIcon: View {
    let icon: Lucide
    var size: CGFloat = 14

    var body: some View {
        Image(nsImage: Lucide.image(icon))
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
    }
}
