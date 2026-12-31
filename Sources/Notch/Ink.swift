import SwiftUI

/// The colours on the notch. It imitates the hardware, so it is black in the light and in the dark appearance,
/// and what is drawn on it is chosen for black: every one of these is at least 4.5:1 against it.
enum Ink {
    static let surface = Color.black
    static let text = Color.white.opacity(0.94)
    static let second = Color.white.opacity(0.64)
    static let line = Color.white.opacity(0.12)
    static let hover = Color.white.opacity(0.10)
    static func of(_ s: ClaudeSession.State) -> Color {
        switch s {
        case .asking: Color(red: 1, green: 0.45, blue: 0.40)
        case .working: Color(red: 1, green: 0.72, blue: 0.28)
        case .idle: Color(red: 0.42, green: 0.84, blue: 0.52)
        }
    }
    /// A shape of its own for each state: the colour is never the only sign.
    static func symbol(_ s: ClaudeSession.State) -> String { switch s { case .asking: "hand.raised.fill"; case .working: "ellipsis"; case .idle: "checkmark" } }
}
