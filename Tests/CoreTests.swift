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
