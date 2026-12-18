import Foundation
import ImageIO
import UniformTypeIdentifiers

public struct Thumbnail: Codable, Equatable, Sendable {
    public let png: Data
    public let originalWidth: Int
    public let originalHeight: Int
}

/// Makes small PNG copies of big images, so the strip does not draw 3000 px screenshots.
public enum Thumbnailer {
    public static func make(from data: Data, maxPixel: Int = 640) -> Thumbnail? {
        CGImageSourceCreateWithData(data as CFData, nil).flatMap { make(from: $0, maxPixel: maxPixel) }
    }

    public static func make(fromFile url: URL, maxPixel: Int = 640) -> Thumbnail? {
        CGImageSourceCreateWithURL(url as CFURL, nil).flatMap { make(from: $0, maxPixel: maxPixel) }
    }

    private static func make(from source: CGImageSource, maxPixel: Int) -> Thumbnail? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int
        else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return Thumbnail(png: output as Data, originalWidth: width, originalHeight: height)
    }
}
