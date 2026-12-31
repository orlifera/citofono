import SwiftUI

/// The black shape, drawn for the right edge: flat against it, round on the inside, and joined to the edge by two
/// small curves like the ones beside the MacBook's own notch. The rect includes the ears.
struct NotchShape: Shape {
    var radius: CGFloat
    var animatableData: CGFloat { get { radius } set { radius = newValue } }
    func path(in r: CGRect) -> Path {
        let e = min(Notch.ear, r.height / 4), q = min(radius, (r.height - 2 * e) / 2, r.width - e)
        var p = Path()
        p.move(to: CGPoint(x: r.maxX, y: r.minY))
        p.addQuadCurve(to: CGPoint(x: r.maxX - e, y: r.minY + e), control: CGPoint(x: r.maxX, y: r.minY + e))
        p.addLine(to: CGPoint(x: r.minX + q, y: r.minY + e))
        p.addQuadCurve(to: CGPoint(x: r.minX, y: r.minY + e + q), control: CGPoint(x: r.minX, y: r.minY + e))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - e - q))
        p.addQuadCurve(to: CGPoint(x: r.minX + q, y: r.maxY - e), control: CGPoint(x: r.minX, y: r.maxY - e))
        p.addLine(to: CGPoint(x: r.maxX - e, y: r.maxY - e))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.maxX, y: r.maxY - e))
        p.closeSubpath(); return p
    }
}
