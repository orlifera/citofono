import Foundation

/// What Claude Code last said about one session: how full its context is, and how much of the plan's limits is used.
/// The status line saves one of these for each session, as it draws.
struct Reading: Equatable {
    var id: String
    /// Percent of the context window in use.
    var context: Double?
    var week: Usage.Limit?, hours: Usage.Limit?
    var at: Date

    static func parse(_ d: Data) -> Reading? {
        guard let o = try? JSONSerialization.jsonObject(with: d) as? [String: Any], let id = o["id"] as? String, !id.isEmpty, let at = (o["at"] as? NSNumber)?.doubleValue else { return nil }
        func percent(_ v: Any?) -> Double? { (v as? NSNumber).map { min(100, max(0, $0.doubleValue)) } }
        func limit(_ key: String) -> Usage.Limit? {
            guard let l = (o["limits"] as? [String: Any])?[key] as? [String: Any], let used = percent(l["used_percentage"]) else { return nil }
            return Usage.Limit(used: used, ends: (l["resets_at"] as? NSNumber).map { Date(timeIntervalSince1970: $0.doubleValue) })
        }
        return Reading(id: id, context: percent((o["context"] as? [String: Any])?["used_percentage"]), week: limit("seven_day"), hours: limit("five_hour"), at: Date(timeIntervalSince1970: at))
    }
}

enum Usage {
    /// A share of a limit, in percent, and when it starts again from nothing.
    struct Limit: Equatable { var used: Double; var ends: Date? }
    enum Level { case fine, high, full }

    /// The newest word on a limit. One whose time has run out says nothing about now.
    static func latest(_ all: [Reading], _ limit: KeyPath<Reading, Limit?>, now: Date) -> Limit? {
        guard let l = all.filter({ $0[keyPath: limit] != nil }).max(by: { $0.at < $1.at })?[keyPath: limit] else { return nil }
        return l.ends.map { $0 > now } ?? true ? l : nil
    }
    static func context(_ all: [Reading], of id: String) -> Double? { all.first { $0.id == id }?.context }
    static func level(_ used: Double) -> Level { used >= 90 ? .full : used >= 70 ? .high : .fine }
    static func percent(_ used: Double?) -> String { used.map { "\(Int($0.rounded()))%" } ?? "–" }
    /// "resets Mon", or "resets in 3 h" on the last day.
    static func resets(_ ends: Date?, now: Date, calendar: Calendar = .current) -> String {
        guard let ends, ends > now else { return "" }
        let s = ends.timeIntervalSince(now)
        return s < 3600 ? "resets in \(max(1, Int(s / 60))) min" : s < 86400 ? "resets in \(Int(s / 3600)) h" : "resets \(calendar.shortWeekdaySymbols[calendar.component(.weekday, from: ends) - 1])"
    }
}
