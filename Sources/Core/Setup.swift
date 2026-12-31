import Foundation

/// Citofono's lines in Claude Code's settings: the hook that follows the sessions, and the wrapping of the status
/// line that keeps usage and context. All of it works on the settings as read from the file, and changes nothing else in them.
enum Setup {
    static let hook = "--citofono-hook", status = "--citofono-status"

    /// Runs Citofono only if it is still where it was: a Mac without the app must not see errors at every event.
    static func hookCommand(_ binary: String) -> String { "[ -x \"\(binary)\" ] && \"\(binary)\" \(hook) || true" }
    private static func ours(_ entry: Any, _ mark: String) -> Bool { ((entry as? [String: Any])?["hooks"] as? [[String: Any]] ?? []).contains { ($0["command"] as? String)?.contains(mark) == true } }

    /// True when every event runs this copy of Citofono.
    static func hooked(_ settings: [String: Any], binary: String) -> Bool {
        let h = settings["hooks"] as? [String: Any] ?? [:]
        return Hook.events.allSatisfy { e in (h[e] as? [Any] ?? []).contains { ours($0, hookCommand(binary)) } }
    }
    static func removeHooks(_ settings: [String: Any]) -> [String: Any] {
        var s = settings; guard var h = s["hooks"] as? [String: Any] else { return s }
        for (event, list) in h { guard let l = list as? [Any] else { continue }; let rest = l.filter { !ours($0, hook) }; h[event] = rest.isEmpty ? nil : rest }
        s["hooks"] = h.isEmpty ? nil : h; return s
    }
    /// Adds the hook to each event, after the hooks that are already there, in place of an older one of ours.
    static func addHooks(_ settings: [String: Any], binary: String) -> [String: Any] {
        var s = removeHooks(settings), h = s["hooks"] as? [String: Any] ?? [:]
        for e in Hook.events { h[e] = (h[e] as? [Any] ?? []) + [["hooks": [["type": "command", "command": hookCommand(binary)]]]] }
        s["hooks"] = h; return s
    }

    // MARK: Status line

    /// The status line command that was there before ours, if ours is there.
    static func wrapped(_ settings: [String: Any]) -> String? {
        guard let c = (settings["statusLine"] as? [String: Any])?["command"] as? String, c.contains(status), let r = c.range(of: #"echo [A-Za-z0-9+/=]+ \| base64 -d"#, options: .regularExpression) else { return nil }
        return Data(base64Encoded: String(c[r].dropFirst(5).dropLast(12))).flatMap { String(data: $0, encoding: .utf8) }
    }
    static func readsStatus(_ settings: [String: Any], binary: String) -> Bool { ((settings["statusLine"] as? [String: Any])?["command"] as? String)?.contains("\"\(binary)\" \(status)") == true }
    /// Puts Citofono in front of the status line: it keeps the numbers, then lets the line that was there draw as before.
    /// Without the app the old line still runs by itself.
    static func wrapStatus(_ settings: [String: Any], binary: String) -> [String: Any] {
        var s = unwrapStatus(settings), line = s["statusLine"] as? [String: Any] ?? ["type": "command"]
        if let old = line["command"] as? String, !old.isEmpty {
            line["command"] = "c=$(echo \(Data(old.utf8).base64EncodedString()) | base64 -d); if [ -x \"\(binary)\" ]; then \"\(binary)\" \(status) \"$c\"; else sh -c \"$c\"; fi"
        } else { line["type"] = "command"; line["command"] = "[ -x \"\(binary)\" ] && \"\(binary)\" \(status) || true" }
        s["statusLine"] = line; return s
    }
    /// Gives the status line back as it was. One that was only ours goes away.
    static func unwrapStatus(_ settings: [String: Any]) -> [String: Any] {
        var s = settings; guard var line = s["statusLine"] as? [String: Any], (line["command"] as? String)?.contains(status) == true else { return s }
        if let old = wrapped(s) { line["command"] = old; s["statusLine"] = line } else { s["statusLine"] = nil }
        return s
    }
    /// What Citofono prints when there was no status line before it.
    static func line(model: String?, context: Double?) -> String { [model, context.map { "context \(Usage.percent($0))" }].compactMap { $0 }.joined(separator: " · ") }
    /// The reading to keep from what Claude Code tells a status line. nil without a usable session name.
    static func reading(_ input: Data, now: Date) -> (id: String, data: Data)? {
        guard let o = try? JSONSerialization.jsonObject(with: input) as? [String: Any], let id = o["session_id"] as? String, id.range(of: "^[A-Za-z0-9_-]{1,128}$", options: .regularExpression) != nil else { return nil }
        var out: [String: Any] = ["id": id, "at": now.timeIntervalSince1970]
        out["context"] = o["context_window"]; out["limits"] = o["rate_limits"]; out["model"] = (o["model"] as? [String: Any])?["display_name"]
        return (try? JSONSerialization.data(withJSONObject: out, options: .sortedKeys)).map { (id, $0) }
    }
}
