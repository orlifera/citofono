import CoreGraphics
import Foundation

/// The measures of the notch, and where it sits.
enum Notch {
    /// Between the notch and the edge of the screen.
    static let gap: CGFloat = 6
    /// Kept free at the top and the bottom of the screen, for the menu bar and the Dock.
    static let margin: CGFloat = 48
    static let closed = CGSize(width: 56, height: 92)
    static let open: CGFloat = 320, head: CGFloat = 78, row: CGFloat = 52, most = 6

    /// Open: the week's usage, then a row for each session, or one line when there is none.
    static func opened(sessions: Int) -> CGSize { CGSize(width: open, height: head + CGFloat(max(1, min(sessions, most))) * row + (sessions > most ? 28 : 0) + 8) }
    static let largest = opened(sessions: most + 1)

    /// The notch on a screen, beside its edge. Closed or open it keeps the same middle, which `along` moves from the top (0)
    /// to the bottom (1) as far as the largest notch still fits. In AppKit's upward coordinates.
    static func frame(_ size: CGSize, on screen: CGRect, left: Bool, along: Double) -> CGRect {
        let room = max(0, screen.height - largest.height - 2 * margin), middle = screen.maxY - margin - largest.height / 2 - room * CGFloat(min(1, max(0, along)))
        return CGRect(x: left ? screen.minX + gap : screen.maxX - gap - size.width, y: middle - size.height / 2, width: size.width, height: size.height)
    }
    /// The pointer counts as on the notch a little before it gets there, and all the way past the edge of the screen.
    static func hit(_ frame: CGRect, left: Bool, reach: CGFloat) -> CGRect {
        CGRect(x: left ? frame.minX - 40 : frame.minX - reach, y: frame.minY - reach, width: frame.width + reach + 40, height: frame.height + 2 * reach)
    }
    /// The state the closed notch marks: the most urgent one, or nil without sessions.
    static func lead(_ s: [ClaudeSession]) -> ClaudeSession.State? { ClaudeSession.State.allCases.first { Claude.count(s, $0) > 0 } }
}
