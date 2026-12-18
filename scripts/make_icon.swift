import AppKit

let size = 1024.0
let output = CommandLine.arguments[1]
let clipboard = #"<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="white" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect width="8" height="4" x="8" y="2" rx="1" ry="1"/><path d="M16 4h2a2 2 0 0 1 2 2v14a2 2 0 0 1-2 2H6a2 2 0 0 1-2-2V6a2 2 0 0 1 2-2h2"/></svg>"#

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let inset = size * 0.09
let square = NSRect(x: inset, y: inset, width: size - inset * 2, height: size - inset * 2)
NSColor(red: 0.31, green: 0.27, blue: 0.90, alpha: 1).setFill()
NSBezierPath(roundedRect: square, xRadius: square.width * 0.225, yRadius: square.width * 0.225).fill()
let glyph = NSImage(data: Data(clipboard.utf8))!
let glyphSize = square.width * 0.56
glyph.draw(in: NSRect(x: (size - glyphSize) / 2, y: (size - glyphSize) / 2, width: glyphSize, height: glyphSize))
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: output))
