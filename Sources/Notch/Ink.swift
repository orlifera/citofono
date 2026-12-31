import SwiftUI

/// The colours on the notch. It is glass, so they are the system's own and follow the appearance.
enum Ink {
    static let second = Color.primary.opacity(0.72)
    static let track = Color.primary.opacity(0.16)
    static let hover = Color.primary.opacity(0.10)
    static func of(_ s: ClaudeSession.State) -> Color { switch s { case .asking: .red; case .working: .orange; case .idle: .green } }
    /// A shape of its own for each state: the colour is never the only sign.
    static func symbol(_ s: ClaudeSession.State) -> String { switch s { case .asking: "hand.raised.fill"; case .working: "ellipsis"; case .idle: "checkmark" } }
    /// How full a limit or a context is.
    static func of(_ l: Usage.Level) -> Color { switch l { case .fine: .primary; case .high: .orange; case .full: .red } }
}
