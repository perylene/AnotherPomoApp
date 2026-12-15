import AppKit

let source = NSImage(contentsOfFile: CommandLine.arguments[1])!
let directory = CommandLine.arguments[2]
let sizes: [(String, Int)] = [
    ("icon_16x16", 16), ("icon_16x16@2x", 32),
    ("icon_32x32", 32), ("icon_32x32@2x", 64),
    ("icon_128x128", 128), ("icon_128x128@2x", 256),
    ("icon_256x256", 256), ("icon_256x256@2x", 512),
    ("icon_512x512", 512), ("icon_512x512@2x", 1024)
]
for (name, size) in sizes {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    rep.size = NSSize(width: size, height: size)
    NSGraphicsContext.saveGraphicsState()
    let context = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.current = context
    context.cgContext.clear(CGRect(x: 0, y: 0, width: size, height: size))
    let scale = CGFloat(size) / 1024
    let rect = NSRect(x: 108.8 * scale, y: 108.8 * scale, width: 806.4 * scale, height: 806.4 * scale)
    NSBezierPath(roundedRect: rect, xRadius: 181.8 * scale, yRadius: 181.8 * scale).addClip()
    source.draw(in: NSRect(x: -40.96 * scale, y: -40.96 * scale, width: 1105.92 * scale, height: 1105.92 * scale),
                from: .zero, operation: .copy, fraction: 1)
    NSGraphicsContext.restoreGraphicsState()
    let data = rep.representation(using: .png, properties: [:])!
    try data.write(to: URL(fileURLWithPath: directory).appendingPathComponent(name + ".png"))
}
