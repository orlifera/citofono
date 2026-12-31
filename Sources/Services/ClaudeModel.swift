import AppKit
import Observation

/// The Claude Code sessions that are open on this Mac: the ones Citofono's own hook follows, and the ones another
/// app's hooks record, if it is here. Those files are only read.
@MainActor @Observable final class ClaudeModel {
    static let shared = ClaudeModel()
    private(set) var sessions: [ClaudeSession] = []
    /// False when nothing on this Mac records sessions.
    private(set) var recorded = false
    /// Moves on when the sessions change and twice a minute, for "5 min" in the list.
    private(set) var now = Date.now
    /// Goes up when a session starts to ask, so the notch can call.
    private(set) var calls = 0
    @ObservationIgnored private let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Grafite/Claude", isDirectory: true)
    /// What the status line last saved about each session, and the limits of the plan from the newest of them.
    private(set) var readings: [Reading] = []
    var week: Usage.Limit? { Usage.latest(readings, \.week, now: now) }
    var hours: Usage.Limit? { Usage.latest(readings, \.hours, now: now) }
    func context(_ s: ClaudeSession) -> Double? { Usage.context(readings, of: s.id) }
    /// Claude's icon, from the app on this Mac.
    @ObservationIgnored private(set) lazy var mark: NSImage? = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.anthropic.claudefordesktop").map { NSWorkspace.shared.icon(forFile: $0.path) }
    @ObservationIgnored private let status = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Citofono/Status", isDirectory: true)
    @ObservationIgnored private var icons: [String: NSImage] = [:]
    @ObservationIgnored private var ticks = 0
    /// Sessions that were already asking when Citofono opened are not news.
    @ObservationIgnored private var started = false

    func start() {
        #if DEBUG
        if let n = ProcessInfo.processInfo.environment["CITOFONO_SAMPLE"].flatMap(Int.init) { recorded = true; sessions = Array(Self.sample.prefix(n)); readings = n == 0 ? [] : Self.sampleReadings
            // For trials: with CITOFONO_ASK the second invented session starts to ask after two seconds.
            if ProcessInfo.processInfo.environment["CITOFONO_ASK"] != nil, n > 1 { Notifier.shared.start(); DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.sessions[1].state = .asking; self.calls += 1; Notifier.shared.asks(self.sessions[1]) } }
            return
        }
        #endif
        Notifier.shared.start(); refresh(); started = true; every(2) { [weak self] in self?.refresh() }
    }
    private func refresh() {
        // The readings change with each message at most, and only the week's are worth a look.
        ticks += 1; if ticks % 3 == 1 {
            let files = (try? FileManager.default.contentsOfDirectory(at: status, includingPropertiesForKeys: [.contentModificationDateKey])) ?? [], week = Date.now.addingTimeInterval(-8 * 86400)
            let r = files.filter { $0.pathExtension == "json" && ((try? $0.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate ?? .distantPast) > week }.prefix(200).compactMap { (try? Data(contentsOf: $0)).flatMap(Reading.parse) }
            if r != readings { readings = r }
        }
        let all = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)
        let own = ((try? FileManager.default.contentsOfDirectory(at: Commands.sessions, includingPropertiesForKeys: nil)) ?? []).filter { $0.pathExtension == "json" }.prefix(64).compactMap { u in (try? Data(contentsOf: u)).flatMap(SessionFile.read).map { (u, $0) } }
        // A session that ended without saying so, for example in a crash: its file is ours to take away.
        for (u, s) in own where !Processes.alive(s.pid) { try? FileManager.default.removeItem(at: u) }
        let mine = own.map(\.1.session), known = all != nil || ClaudeSettings.shared.hooked
        if known != recorded { recorded = known }
        // A file can outlive its session, for example after a crash: the process tells.
        let theirs = (all ?? []).filter { $0.pathExtension == "json" }.prefix(64).compactMap { (try? Data(contentsOf: $0)).flatMap(ClaudeSession.parse) }.filter { s in !mine.contains { $0.id == s.id } }
        let live = Claude.sorted((mine + theirs).filter { Processes.alive($0.pid) })
        if live != sessions {
            let before = Set(sessions.filter { $0.state == .asking }.map(\.id))
            let new = live.filter { $0.state == .asking && !before.contains($0.id) }
            if started { if !new.isEmpty { calls += 1 }; new.forEach(Notifier.shared.asks) }
            Notifier.shared.settled(before.filter { id in !live.contains { $0.id == id && $0.state == .asking } })
            sessions = live; now = .now
        } else if !live.isEmpty, Date.now.timeIntervalSince(now) >= 30 { now = .now }
    }
    /// Brings forward the app the session runs in.
    func show(_ s: ClaudeSession) { if let id = s.app { NSRunningApplication.runningApplications(withBundleIdentifier: id).first?.activate() } }
    /// The icon of the app a session runs in: its terminal or editor.
    func icon(_ s: ClaudeSession) -> NSImage? {
        guard let id = s.app else { return nil }
        if let i = icons[id] { return i }
        guard let u = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) else { return nil }
        let i = NSWorkspace.shared.icon(forFile: u.path); icons[id] = i; return i
    }
    #if DEBUG
    /// Invented sessions, for pictures: CITOFONO_SAMPLE says how many.
    private static let sample: [ClaudeSession] = [
        .init(id: "1", state: .asking, folder: "/work/shop", app: "com.apple.Terminal", pid: 2, first: "add gift cards to the checkout", since: .now.addingTimeInterval(-140)),
        .init(id: "2", state: .working, folder: "/work/tide-clock", app: "com.apple.Terminal", pid: 2, first: "the moon phase is a day late", since: .now.addingTimeInterval(-760)),
        .init(id: "3", state: .idle, folder: "/work/bakery-site", app: "com.apple.dt.Xcode", pid: 2, first: "new opening hours for August", since: .now.addingTimeInterval(-5400)),
        .init(id: "4", state: .idle, folder: "/work/notes", app: "com.apple.Terminal", pid: 2, first: nil, since: .now.addingTimeInterval(-90000)),
    ]
    private static let sampleReadings: [Reading] = [
        .init(id: "1", context: 71, week: .init(used: 42, ends: .now.addingTimeInterval(3 * 86400)), hours: .init(used: 18, ends: .now.addingTimeInterval(7000)), at: .now),
        .init(id: "2", context: 34, week: nil, hours: nil, at: .now.addingTimeInterval(-60)), .init(id: "3", context: 93, week: nil, hours: nil, at: .now.addingTimeInterval(-90)),
    ]
    #endif
}
