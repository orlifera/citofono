// A plain wall behind the notch while scripts/pictures.sh takes its pictures, so that nothing of the desktop is in them.
//   swift scripts/backdrop.swift x y width height      (AppKit's coordinates; runs until it is stopped)
import AppKit

final class Wall: NSView {
    override func draw(_ r: NSRect) {
        func c(_ h: Int, _ a: CGFloat = 1) -> NSColor { NSColor(srgbRed: CGFloat(h >> 16 & 255) / 255, green: CGFloat(h >> 8 & 255) / 255, blue: CGFloat(h & 255) / 255, alpha: a) }
        NSGradient(starting: c(0x0f2238), ending: c(0x1d3a5c))!.draw(in: bounds, angle: 35)
        // Two soft lights, for the glass to have something to bend.
        guard let g = NSGraphicsContext.current?.cgContext else { return }
        for (x, y, size, colour) in [(0.0, 0.62, 0.55, 0xd97757), (0.42, 0.08, 0.6, 0x3f7fb5)] {
            let stops = [0.5, 0.32, 0.16, 0.05, 0].map { c(colour, $0).cgColor } as CFArray, at = CGPoint(x: bounds.width * x, y: bounds.height * y)
            guard let glow = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops, locations: [0, 0.3, 0.6, 0.85, 1]) else { continue }
            g.drawRadialGradient(glow, startCenter: at, startRadius: 0, endCenter: at, endRadius: bounds.width * size, options: [])
        }
    }
}
let a = CommandLine.arguments.dropFirst().compactMap { Double($0) }
guard a.count == 4 else { print("x y width height"); exit(1) }
let app = NSApplication.shared; app.setActivationPolicy(.accessory)
let w = NSPanel(contentRect: NSRect(x: a[0], y: a[1], width: a[2], height: a[3]), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
w.contentView = Wall(); w.level = NSWindow.Level(rawValue: NSWindow.Level.statusBar.rawValue - 1); w.ignoresMouseEvents = true; w.hasShadow = false; w.orderFrontRegardless()
app.run()
