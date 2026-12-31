import XCTest

final class CoreTests: XCTestCase {
    func testClaudeSessions() throws {
        func file(_ id: String, _ state: String, pid: Any = 500, turn: String? = nil, event: String? = "2026-01-05T10:00:00.000Z", folder: String = "/work/shop", first: String = "") -> Data {
            var o: [String: Any] = ["id": id, "stato": state, "pid": pid, "cartella": folder, "primaIstruzione": first, "app": "com.example.term"]
            o["inizioTurno"] = turn; o["ultimoEvento"] = event; return try! JSONSerialization.data(withJSONObject: o)
        }
        let at = { (s: String) in ISO8601DateFormatter().date(from: s)! }
        let ask = try XCTUnwrap(ClaudeSession.parse(file("a", "permesso", first: "fix the cart")))
        XCTAssertEqual(ask, ClaudeSession(id: "a", state: .asking, folder: "/work/shop", app: "com.example.term", pid: 500, first: "fix the cart", since: at("2026-01-05T10:00:00Z")))
        XCTAssertEqual(ask.name, "shop"); XCTAssertEqual(ClaudeSession.parse(file("q", "domanda"))?.state, .asking); XCTAssertEqual(ClaudeSession.parse(file("r", "pronta"))?.state, .idle)
        let work = try XCTUnwrap(ClaudeSession.parse(file("w", "lavora", turn: "2026-01-05T09:30:00.000Z"))), done = try XCTUnwrap(ClaudeSession.parse(file("d", "aspetta", event: "2026-01-05T09:00:00.000Z", folder: "/")))
        XCTAssertEqual(work.since, at("2026-01-05T09:30:00Z"), "a working session counts from the start of its turn"); XCTAssertNil(work.first); XCTAssertEqual(done.name, "Session")
        let late = try XCTUnwrap(ClaudeSession.parse(file("l", "aspetta", event: nil, folder: ""))); XCTAssertNil(late.since); XCTAssertEqual(late.name, "Session")
        for bad in [Data("oops".utf8), Data("[]".utf8), file("", "lavora"), file("x", "nuovo"), file("x", "lavora", pid: 1), file("x", "lavora", pid: "7"), file("x", "lavora", pid: 99_999_999_999)] { XCTAssertNil(ClaudeSession.parse(bad)) }
        XCTAssertEqual(ClaudeSession.parse(Data(#"{"id":"n","stato":"pronta","pid":9}"#.utf8)), ClaudeSession(id: "n", state: .idle, folder: "", app: nil, pid: 9, first: nil, since: nil))
        var later = late; later.id = "m"
        let all = [late, done, work, ask]
        XCTAssertEqual(Claude.sorted(all).map(\.id), ["a", "w", "d", "l"], "who asks first, and the one without a time last in its group")
        XCTAssertEqual(Claude.sorted([later, late, done]).map(\.id), ["d", "l", "m"])
        XCTAssertEqual(ClaudeSession.State.allCases.map { Claude.count(all, $0) }, [1, 1, 2])
        XCTAssertEqual(Claude.summary(all), "Claude Code: 1 asks you, 1 working, 2 waiting for you"); XCTAssertEqual(Claude.summary([work]), "Claude Code: 1 working")
        let now = at("2026-01-05T10:00:30Z")
        XCTAssertEqual([ask.since, work.since, done.since, at("2026-01-02T09:00:00Z"), at("2026-01-06T00:00:00Z"), nil].map { Claude.ago($0, now: now) }, ["now", "30 min", "1 h", "3 d", "now", ""])
        XCTAssertEqual(Notch.lead(all), .asking); XCTAssertEqual(Notch.lead([done, work]), .working); XCTAssertEqual(Notch.lead([done]), .idle); XCTAssertNil(Notch.lead([]))
    }
    func testNotchSizes() {
        XCTAssertEqual(Notch.opened(sessions: 0), Notch.opened(sessions: 1), "an empty notch has room for its one line")
        XCTAssertEqual(Notch.opened(sessions: 3).height - Notch.opened(sessions: 2).height, Notch.row)
        XCTAssertEqual(Notch.opened(sessions: 40), Notch.largest, "past six rows there is one more line, however many are left")
        XCTAssertEqual(Notch.largest.height - Notch.opened(sessions: 6).height, 28)
    }
    func testNotchSitsBesideTheEdge() {
        let screen = CGRect(x: 0, y: 0, width: 1500, height: 1000), tall = Notch.largest.height
        let shut = Notch.frame(Notch.closed, on: screen, left: false, along: 0.5), wide = Notch.frame(Notch.opened(sessions: 2), on: screen, left: false, along: 0.5)
        XCTAssertEqual(shut, CGRect(x: 1438, y: 454, width: 56, height: 92)); XCTAssertEqual(wide.maxX, 1494); XCTAssertEqual(wide.midY, shut.midY, "open or closed, the same middle")
        XCTAssertEqual(Notch.frame(Notch.closed, on: screen, left: true, along: 0).minX, 6)
        XCTAssertEqual(Notch.frame(Notch.largest, on: screen, left: true, along: 0).maxY, 952, "the largest one stops at the top margin")
        XCTAssertEqual(Notch.frame(Notch.largest, on: screen, left: false, along: 7).minY, 48, "and at the bottom one"); XCTAssertEqual(Notch.frame(Notch.largest, on: screen, left: false, along: -1).maxY, 952)
        XCTAssertEqual(Notch.frame(Notch.largest, on: CGRect(x: 0, y: 0, width: 400, height: 150), left: false, along: 0.5).maxY, 102, "a screen too short keeps it under the top margin"); XCTAssertGreaterThan(tall, 150)
        let f = CGRect(x: 1438, y: 454, width: 56, height: 92)
        XCTAssertEqual(Notch.hit(f, left: false, reach: 6), CGRect(x: 1432, y: 448, width: 102, height: 104)); XCTAssertTrue(Notch.hit(f, left: false, reach: 6).contains(CGPoint(x: 1499.5, y: 500)), "the last pixel of the screen counts")
        XCTAssertEqual(Notch.hit(CGRect(x: 6, y: 454, width: 56, height: 92), left: true, reach: 6), CGRect(x: -34, y: 448, width: 102, height: 104))
    }
    func testUsage() throws {
        let file = Data(#"{"id":"a","context":{"used_percentage":37,"context_window_size":1000000},"limits":{"seven_day":{"used_percentage":9,"resets_at":1799197200},"five_hour":{"used_percentage":140}},"model":"M","at":1798716427.4}"#.utf8)
        let a = try XCTUnwrap(Reading.parse(file)), at = Date(timeIntervalSince1970: 1798716427.4), ends = Date(timeIntervalSince1970: 1799197200)
        XCTAssertEqual(a, Reading(id: "a", context: 37, week: .init(used: 9, ends: ends), hours: .init(used: 100, ends: nil), at: at))
        let bare = try XCTUnwrap(Reading.parse(Data(#"{"id":"b","context":null,"limits":null,"at":1798716500}"#.utf8))); XCTAssertNil(bare.context); XCTAssertNil(bare.week); XCTAssertNil(bare.hours)
        for bad in ["oops", "[]", #"{"id":"","at":1}"#, #"{"id":"x"}"#, #"{"id":"x","at":"soon"}"#] { XCTAssertNil(Reading.parse(Data(bad.utf8))) }
        XCTAssertNil(Reading.parse(Data(#"{"id":"x","at":1,"limits":{"seven_day":{"resets_at":5}}}"#.utf8))?.week, "a limit without a percentage is no limit")
        let old = Reading(id: "c", context: 80, week: .init(used: 55, ends: ends), hours: nil, at: at.addingTimeInterval(-900)), all = [old, bare, a]
        XCTAssertEqual(Usage.latest(all, \.week, now: at), .init(used: 9, ends: ends), "the newest reading that has one"); XCTAssertEqual(Usage.latest(all, \.hours, now: at)?.used, 100, "no end known: it still counts")
        XCTAssertNil(Usage.latest(all, \.week, now: ends), "after the week has ended the old number says nothing"); XCTAssertNil(Usage.latest([bare], \.week, now: at))
        XCTAssertEqual(Usage.context(all, of: "c"), 80); XCTAssertNil(Usage.context(all, of: "b")); XCTAssertNil(Usage.context(all, of: "nobody"))
        XCTAssertEqual([0, 69.9, 70, 89.9, 90, 100].map(Usage.level), [.fine, .fine, .high, .high, .full, .full])
        XCTAssertEqual([Usage.percent(9.4), Usage.percent(99.5), Usage.percent(nil)], ["9%", "100%", "–"])
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!; utc.locale = Locale(identifier: "en_US")
        XCTAssertEqual(Usage.resets(ends, now: at, calendar: utc), "resets Wed"); XCTAssertEqual(Usage.resets(ends, now: ends.addingTimeInterval(-7300), calendar: utc), "resets in 2 h")
        XCTAssertEqual(Usage.resets(ends, now: ends.addingTimeInterval(-600)), "resets in 10 min"); XCTAssertEqual(Usage.resets(ends, now: ends.addingTimeInterval(-5)), "resets in 1 min")
        XCTAssertEqual(Usage.resets(ends, now: ends), ""); XCTAssertEqual(Usage.resets(nil, now: at), "")
    }
    func testHook() throws {
        func event(_ name: String, _ more: [String: Any] = [:]) -> Hook.Event { Hook.Event.read(try! JSONSerialization.data(withJSONObject: ["session_id": "s1", "hook_event_name": name, "cwd": "/work/shop"].merging(more) { $1 }))! }
        let t = Date(timeIntervalSince1970: 1_000), later = t.addingTimeInterval(60)
        for bad in ["oops", #"{"hook_event_name":"Stop"}"#, #"{"session_id":"../x","hook_event_name":"Stop"}"#, #"{"session_id":"s1"}"#] { XCTAssertNil(Hook.Event.read(Data(bad.utf8))) }
        let born = try XCTUnwrap(Hook.apply(event("SessionStart"), to: nil, app: "com.example.term", pid: 500, now: t))
        XCTAssertEqual(born, SessionFile(id: "s1", state: .idle, folder: "/work/shop", app: "com.example.term", pid: 500, first: nil, turn: nil, event: t))
        let asked = try XCTUnwrap(Hook.apply(event("UserPromptSubmit", ["prompt": "  fix the cart\nand the rest"]), to: born, app: nil, pid: 501, now: later))
        XCTAssertEqual(asked.state, .working); XCTAssertEqual(asked.first, "fix the cart"); XCTAssertEqual(asked.turn, later); XCTAssertEqual(asked.app, "com.example.term", "an event without the app keeps the one known"); XCTAssertEqual(asked.pid, 501)
        XCTAssertEqual(Hook.apply(event("UserPromptSubmit", ["prompt": "again"]), to: asked, app: nil, pid: 501, now: later)?.first, "fix the cart", "the first thing asked stays")
        XCTAssertNil(Hook.apply(event("UserPromptSubmit", ["prompt": "\n"]), to: born, app: nil, pid: 501, now: later)?.first)
        let asks = try XCTUnwrap(Hook.apply(event("Notification", ["notification_type": "permission_prompt"]), to: asked, app: nil, pid: 501, now: later)); XCTAssertEqual(asks.state, .asking)
        XCTAssertEqual(Hook.apply(event("Notification", ["notification_type": "elicitation_dialog"]), to: asked, app: nil, pid: 501, now: later)?.state, .asking)
        XCTAssertEqual(Hook.apply(event("Notification", ["notification_type": "idle_prompt"]), to: asks, app: nil, pid: 501, now: later)?.state, .asking, "a question stays a question")
        XCTAssertEqual(Hook.apply(event("Notification", ["notification_type": "idle_prompt"]), to: asked, app: nil, pid: 501, now: later)?.state, .idle)
        XCTAssertEqual(Hook.apply(event("Notification", ["notification_type": "other"]), to: asks, app: nil, pid: 501, now: later.addingTimeInterval(9)), asks, "a notice we do not know changes nothing")
        let answered = try XCTUnwrap(Hook.apply(event("PostToolUse"), to: asks, app: nil, pid: 501, now: later.addingTimeInterval(5))); XCTAssertEqual(answered.state, .working); XCTAssertEqual(answered.turn, later, "the turn began when it was asked")
        XCTAssertEqual(Hook.apply(event("PreToolUse"), to: born, app: nil, pid: 501, now: later)?.turn, later); XCTAssertEqual(Hook.apply(event("PreToolUse"), to: answered, app: nil, pid: 501, now: t)?.event, t)
        let done = try XCTUnwrap(Hook.apply(event("Stop"), to: answered, app: nil, pid: 501, now: later)); XCTAssertEqual(done.state, .idle); XCTAssertNil(done.turn)
        XCTAssertNil(Hook.apply(event("SessionEnd"), to: done, app: nil, pid: 501, now: later)); XCTAssertEqual(Hook.apply(event("Mystery"), to: done, app: nil, pid: 9, now: t), done); XCTAssertNil(Hook.apply(event("Mystery"), to: nil, app: nil, pid: 9, now: t))
        XCTAssertEqual(Hook.apply(Hook.Event(id: "s2", name: "Stop", folder: "/late", prompt: nil, notice: nil), to: SessionFile(id: "s2", state: .working, folder: "", app: nil, pid: 3, first: nil, turn: t, event: t), app: nil, pid: 3, now: t)?.folder, "/late")
        XCTAssertEqual(SessionFile.read(asked.data), asked); XCTAssertNil(SessionFile.read(Data("oops".utf8)))
        XCTAssertEqual(asked.session, ClaudeSession(id: "s1", state: .working, folder: "/work/shop", app: "com.example.term", pid: 501, first: "fix the cart", since: later)); XCTAssertEqual(done.session.since, later)
        var odd = asked; odd.turn = nil; XCTAssertEqual(odd.session.since, later)
    }
    func testSetup() throws {
        let bin = "/Applications/Citofono.app/Contents/MacOS/Citofono", other: [String: Any] = ["hooks": [["type": "command", "command": "say hi"]]]
        let start: [String: Any] = ["model": "x", "hooks": ["Stop": [other], "Other": [other]], "statusLine": ["type": "command", "command": "sh ~/line.sh 'a b'", "padding": 0]]
        XCTAssertFalse(Setup.hooked(start, binary: bin)); XCTAssertFalse(Setup.hooked([:], binary: bin))
        let on = Setup.addHooks(start, binary: bin), hooks = try XCTUnwrap(on["hooks"] as? [String: [[String: Any]]])
        XCTAssertTrue(Setup.hooked(on, binary: bin)); XCTAssertFalse(Setup.hooked(on, binary: "/elsewhere/Citofono"), "a copy of the app somewhere else is not this one")
        XCTAssertEqual(Set(hooks.keys), Set(Hook.events + ["Other"])); XCTAssertEqual(hooks["Stop"]?.count, 2, "after the hook that was there"); XCTAssertEqual(on["model"] as? String, "x")
        XCTAssertEqual((Setup.addHooks(Setup.addHooks(on, binary: "/old/Citofono"), binary: bin)["hooks"] as? [String: [Any]])?["Stop"]?.count, 2, "turning it on again does not add a second one")
        XCTAssertEqual(Setup.removeHooks(on) as NSDictionary, start as NSDictionary); XCTAssertNil(Setup.removeHooks(Setup.addHooks([:], binary: bin))["hooks"]); XCTAssertEqual(Setup.removeHooks(["hooks": ["Stop": "odd"]]) as NSDictionary, ["hooks": ["Stop": "odd"]] as NSDictionary)
        let wrapped = Setup.wrapStatus(start, binary: bin), line = try XCTUnwrap(wrapped["statusLine"] as? [String: Any])
        XCTAssertTrue(Setup.readsStatus(wrapped, binary: bin)); XCTAssertFalse(Setup.readsStatus(start, binary: bin)); XCTAssertEqual(line["padding"] as? Int, 0)
        XCTAssertEqual(Setup.wrapped(wrapped), "sh ~/line.sh 'a b'"); XCTAssertNil(Setup.wrapped(start))
        XCTAssertEqual(Setup.wrapStatus(wrapped, binary: bin) as NSDictionary, wrapped as NSDictionary, "wrapping twice keeps the first line, not a wrapping of ours")
        XCTAssertEqual(Setup.unwrapStatus(wrapped) as NSDictionary, start as NSDictionary); XCTAssertEqual(Setup.unwrapStatus(start) as NSDictionary, start as NSDictionary)
        let alone = Setup.wrapStatus(["model": "x"], binary: bin); XCTAssertTrue(Setup.readsStatus(alone, binary: bin)); XCTAssertNil(Setup.wrapped(alone)); XCTAssertEqual(Setup.unwrapStatus(alone) as NSDictionary, ["model": "x"] as NSDictionary)
        XCTAssertTrue(Setup.readsStatus(Setup.wrapStatus(["statusLine": ["type": "command", "command": ""]], binary: bin), binary: bin))
        XCTAssertEqual(Setup.line(model: "Fable", context: 37.2), "Fable · context 37%"); XCTAssertEqual(Setup.line(model: nil, context: nil), "")
        let input = Data(#"{"session_id":"s1","model":{"display_name":"M"},"context_window":{"used_percentage":37},"rate_limits":{"seven_day":{"used_percentage":9,"resets_at":2000}}}"#.utf8)
        let kept = try XCTUnwrap(Setup.reading(input, now: Date(timeIntervalSince1970: 1_500))), r = try XCTUnwrap(Reading.parse(kept.data))
        XCTAssertEqual(kept.id, "s1"); XCTAssertEqual(r, Reading(id: "s1", context: 37, week: .init(used: 9, ends: Date(timeIntervalSince1970: 2_000)), hours: nil, at: Date(timeIntervalSince1970: 1_500)))
        XCTAssertNil(Setup.reading(Data(#"{"session_id":"a/b"}"#.utf8), now: .now)); XCTAssertNil(Setup.reading(Data("oops".utf8), now: .now))
    }
    func testSettings() throws {
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: Data("{}".utf8)), AppState())
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: Data(#"{"left":true,"along":9}"#.utf8)).along, 1)
        XCTAssertTrue(AppState().notify); XCTAssertFalse(try JSONDecoder().decode(AppState.self, from: Data(#"{"notify":false}"#.utf8)).notify)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); defer { try? FileManager.default.removeItem(at: dir) }
        let s = Store(folder: dir); var told = 0; s.onChange.append { told += 1 }
        s.update { $0.left = true }; s.update { $0.left = true }; XCTAssertEqual(told, 1); XCTAssertTrue(Store(folder: dir).state.left)
        try Data("oops".utf8).write(to: dir.appendingPathComponent("state.json")); XCTAssertEqual(Store(folder: dir).state, AppState()); XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("state.json.damaged").path))
    }
}
