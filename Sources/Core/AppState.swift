import Foundation

/// What the app remembers. A key that is missing from the file keeps its default.
struct AppState: Codable, Equatable {
    /// The edge of the screen the notch sits on.
    var left = false
    /// Where along the edge, from 0 at the top to 1 at the bottom.
    var along = 0.5
    /// Whether a session that starts to ask also sends a notification.
    var notify = true

    init() {}
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: CodingKeys.self)
        left = try c.decodeIfPresent(Bool.self, forKey: .left) ?? false
        notify = try c.decodeIfPresent(Bool.self, forKey: .notify) ?? true
        along = min(1, max(0, try c.decodeIfPresent(Double.self, forKey: .along) ?? 0.5))
    }
}
