// Renders the FloatBrowser app icon to AppIcon.icns.
// Usage: swift icon/make_icon.swift   (run from the mac folder)
import Cocoa

func render(_ size: CGFloat) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = size / 1024

    // Background: rounded square with a violet-to-teal gradient
    let bg = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let bgPath = NSBezierPath(roundedRect: bg, xRadius: 185 * s, yRadius: 185 * s)
    NSGradient(colors: [NSColor(srgbRed: 0.42, green: 0.25, blue: 0.95, alpha: 1),
                        NSColor(srgbRed: 0.10, green: 0.75, blue: 0.85, alpha: 1)])!
        .draw(in: bgPath, angle: -60)

    // Back window (faded)
    let back = NSRect(x: 210 * s, y: 250 * s, width: 470 * s, height: 360 * s)
    NSColor(white: 1, alpha: 0.30).setFill()
    NSBezierPath(roundedRect: back, xRadius: 40 * s, yRadius: 40 * s).fill()

    // Front floating window with shadow
    let shadow = NSShadow()
    shadow.shadowColor = NSColor(white: 0, alpha: 0.35)
    shadow.shadowBlurRadius = 40 * s
    shadow.shadowOffset = NSSize(width: 0, height: -18 * s)
    NSGraphicsContext.saveGraphicsState()
    shadow.set()
    let front = NSRect(x: 360 * s, y: 380 * s, width: 460 * s, height: 360 * s)
    NSColor.white.setFill()
    NSBezierPath(roundedRect: front, xRadius: 40 * s, yRadius: 40 * s).fill()
    NSGraphicsContext.restoreGraphicsState()

    // Title bar dots
    let dots: [NSColor] = [.systemRed, .systemYellow, .systemGreen]
    for (i, c) in dots.enumerated() {
        c.setFill()
        NSBezierPath(ovalIn: NSRect(x: (395 + CGFloat(i) * 48) * s, y: 685 * s, width: 30 * s, height: 30 * s)).fill()
    }
    // Play triangle in the front window
    let play = NSBezierPath()
    play.move(to: NSPoint(x: 555 * s, y: 610 * s))
    play.line(to: NSPoint(x: 555 * s, y: 450 * s))
    play.line(to: NSPoint(x: 680 * s, y: 530 * s))
    play.close()
    NSColor(srgbRed: 0.42, green: 0.25, blue: 0.95, alpha: 1).setFill()
    play.fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let fm = FileManager.default
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? fm.removeItem(at: iconset)
try! fm.createDirectory(at: iconset, withIntermediateDirectories: true)
for base in [16, 32, 128, 256, 512] {
    try! render(CGFloat(base)).write(to: iconset.appendingPathComponent("icon_\(base)x\(base).png"))
    try! render(CGFloat(base * 2)).write(to: iconset.appendingPathComponent("icon_\(base)x\(base)@2x.png"))
}
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", "icon/AppIcon.icns"]
try! p.run(); p.waitUntilExit()
print("Wrote icon/AppIcon.icns")
