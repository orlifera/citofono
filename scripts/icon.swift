// Draws the app icon: swift scripts/icon.swift   (writes Resources/icon.icns and docs/icon.png)
import AppKit

func draw(_ px: Int) -> Data {
    let r = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: r)
    let t = NSAffineTransform(); t.scale(by: CGFloat(px) / 1024); t.concat()
    func c(_ v: Int, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: CGFloat(v >> 16) / 255, green: CGFloat(v >> 8 & 255) / 255, blue: CGFloat(v & 255) / 255, alpha: a) }
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ q: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: q, yRadius: q) }
    box(100, 100, 824, 824, 186).addClip()
    // A screen in the evening, and the notch on its right edge with one session calling.
    NSGradient(colors: [c(0x2c6e7f), c(0x1a3f52)])!.draw(in: NSRect(x: 100, y: 100, width: 824, height: 824), angle: -90)
    c(0xffffff, 0.10).setFill(); box(190, 560, 380, 190, 36).fill(); c(0xffffff, 0.07).setFill(); box(190, 300, 300, 200, 36).fill()
    NSGraphicsContext.saveGraphicsState()
    let shade = NSShadow(); shade.shadowColor = c(0x000000, 0.4); shade.shadowBlurRadius = 50; shade.shadowOffset = NSSize(width: -10, height: -14); shade.set()
    c(0x000000).setFill(); box(640, 250, 400, 524, 110).fill(); NSGraphicsContext.restoreGraphicsState()
    for (i, colour) in [0xff7366, 0xffb847, 0x6bd685].enumerated() {
        let y = 620 - CGFloat(i) * 150
        c(colour, i == 0 ? 1 : 0.9).setFill(); NSBezierPath(ovalIn: NSRect(x: 716, y: y, width: 92, height: 92)).fill()
        if i == 0 { c(colour, 0.28).setFill(); NSBezierPath(ovalIn: NSRect(x: 692, y: y - 24, width: 140, height: 140)).fill() }
        c(0xffffff, i == 0 ? 0.9 : 0.4).setFill(); box(836, y + 34, 60, 24, 12).fill()
    }
    NSGraphicsContext.restoreGraphicsState(); return r.representation(using: .png, properties: [:])!
}
let set = FileManager.default.temporaryDirectory.appendingPathComponent("citofono.iconset"); try? FileManager.default.removeItem(at: set); try! FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] { try! draw(s).write(to: set.appendingPathComponent("icon_\(s)x\(s).png")); try! draw(s * 2).write(to: set.appendingPathComponent("icon_\(s)x\(s)@2x.png")) }
let p = Process(); p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil"); p.arguments = ["-c", "icns", set.path, "-o", "Resources/icon.icns"]; try! p.run(); p.waitUntilExit()
try! draw(256).write(to: URL(fileURLWithPath: "docs/icon.png"))
