import CoreGraphics
import Foundation

/// The measures of the notch, and where it sits. Sizes are of the black shape itself; the ears are extra.
enum Notch {
    /// How far the curve that joins the notch to the edge reaches, above and below it.
    static let ear: CGFloat = 8
    static let open: CGFloat = 304, row: CGFloat = 48, head: CGFloat = 46, most = 7

    /// Closed: a sliver without sessions, a tab with its icon otherwise, taller when it also shows a number.
    static func closed(sessions: Int) -> CGSize { sessions == 0 ? CGSize(width: 7, height: 64) : CGSize(width: 34, height: sessions > 1 ? 74 : 58) }
    /// Open: the heading and a row for each session, or one line when there is none.
    static func opened(sessions: Int) -> CGSize { CGSize(width: open, height: head + CGFloat(max(1, min(sessions, most))) * row + (sessions > most ? 30 : 0) + 10) }

    /// The notch on a screen, flush with its edge. `along` runs from the top (0) to the bottom (1), in AppKit's upward coordinates.
    static func frame(_ size: CGSize, on screen: CGRect, left: Bool, along: Double) -> CGRect {
        let room = max(0, screen.height - size.height - 2 * margin), y = screen.maxY - margin - size.height - room * CGFloat(min(1, max(0, along)))
        return CGRect(x: left ? screen.minX : screen.maxX - size.width, y: y, width: size.width, height: size.height)
    }
    /// Kept free at the top and the bottom of the screen, for the menu bar and the Dock.
    static let margin: CGFloat = 48

    /// The pointer counts as on the notch a little before it gets there, and past the edge of the screen.
    static func hit(_ frame: CGRect, left: Bool, reach: CGFloat) -> CGRect {
        CGRect(x: left ? frame.minX - 40 : frame.minX - reach, y: frame.minY - reach, width: frame.width + reach + 40, height: frame.height + 2 * reach)
    }
    /// What the closed notch shows: the most urgent state, or nil without sessions.
    static func lead(_ s: [ClaudeSession]) -> ClaudeSession.State? { ClaudeSession.State.allCases.first { Claude.count(s, $0) > 0 } }
}
