import Foundation

/// What Citofono keeps about one session that its own hook follows: one small file each.
struct SessionFile: Codable, Equatable {
    var id: String, state: ClaudeSession.State, folder: String
    /// The app the session runs in, as its bundle identifier, and the process of Claude Code itself.
    var app: String?, pid: Int32
    /// The start of what was first asked.
    var first: String?
    /// When the turn in progress began, and when the last event came.
    var turn: Date?, event: Date

    static func read(_ d: Data) -> SessionFile? { let c = JSONDecoder(); c.dateDecodingStrategy = .secondsSince1970; return try? c.decode(SessionFile.self, from: d) }
    var data: Data { let c = JSONEncoder(); c.dateEncodingStrategy = .secondsSince1970; c.outputFormatting = .sortedKeys; return (try? c.encode(self)) ?? Data() }
    var session: ClaudeSession { ClaudeSession(id: id, state: state, folder: folder, app: app, pid: pid, first: first, since: state == .working ? turn ?? event : event) }
}
extension ClaudeSession.State: Codable {}

/// Claude Code runs a command at each event of a session and tells it the event. This turns events into the session's state.
enum Hook {
    /// The events Citofono asks for. The two around a tool are how it knows that a question was answered.
    static let events = ["SessionStart", "UserPromptSubmit", "PreToolUse", "PostToolUse", "Notification", "Stop", "SessionEnd"]

    struct Event: Equatable {
        var id: String, name: String, folder: String, prompt: String?, notice: String?
        /// nil for anything that is not an event of a session with a usable name.
        static func read(_ d: Data) -> Event? {
            guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let id = o["session_id"] as? String, id.range(of: "^[A-Za-z0-9_-]{1,128}$", options: .regularExpression) != nil,
                  let name = o["hook_event_name"] as? String else { return nil }
            return Event(id: id, name: name, folder: o["cwd"] as? String ?? "", prompt: o["prompt"] as? String, notice: o["notification_type"] as? String)
        }
    }

    /// The session after an event. nil means that it ended and its file goes.
    static func apply(_ e: Event, to old: SessionFile?, app: String?, pid: Int32, now: Date) -> SessionFile? {
        var s = old ?? SessionFile(id: e.id, state: .idle, folder: e.folder, app: app, pid: pid, first: nil, turn: nil, event: now)
        s.pid = pid; s.app = app ?? s.app; if !e.folder.isEmpty && s.folder.isEmpty { s.folder = e.folder }
        switch e.name {
        case "SessionEnd": return nil
        case "SessionStart": s.state = .idle; s.turn = nil
        case "UserPromptSubmit":
            s.state = .working; s.turn = now
            if s.first == nil, let p = e.prompt?.split(whereSeparator: \.isNewline).first.map({ $0.trimmingCharacters(in: .whitespaces) }), !p.isEmpty { s.first = String(p.prefix(60)) }
        case "PreToolUse", "PostToolUse": if s.state != .working { s.state = .working; s.turn = s.turn ?? now }
        case "Notification":
            switch e.notice {
            case "permission_prompt", "elicitation_dialog": s.state = .asking
            case "idle_prompt": if s.state == .working { s.state = .idle; s.turn = nil } // a question stays a question, however long it waits
            default: return old
            }
        case "Stop": s.state = .idle; s.turn = nil
        default: return old
        }
        s.event = now; return s
    }
}
