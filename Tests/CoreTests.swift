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
        XCTAssertEqual(Notch.closed(sessions: 0), CGSize(width: 7, height: 64)); XCTAssertEqual(Notch.closed(sessions: 1).height, 58); XCTAssertEqual(Notch.closed(sessions: 3), CGSize(width: 34, height: 74))
        XCTAssertEqual(Notch.opened(sessions: 0), Notch.opened(sessions: 1), "an empty notch has room for its one line")
        XCTAssertEqual(Notch.opened(sessions: 3).height - Notch.opened(sessions: 2).height, Notch.row)
        XCTAssertEqual(Notch.opened(sessions: 40), Notch.opened(sessions: 8), "past seven rows there is one more line, however many are left")
        XCTAssertEqual(Notch.opened(sessions: 8).height - Notch.opened(sessions: 7).height, 30)
    }
    func testNotchSitsOnTheEdge() {
        let screen = CGRect(x: 0, y: 0, width: 1500, height: 1000), size = CGSize(width: 300, height: 200)
        XCTAssertEqual(Notch.frame(size, on: screen, left: false, along: 0.5), CGRect(x: 1200, y: 400, width: 300, height: 200))
        XCTAssertEqual(Notch.frame(size, on: screen, left: true, along: 0), CGRect(x: 0, y: 752, width: 300, height: 200))
        XCTAssertEqual(Notch.frame(size, on: screen, left: false, along: 7).minY, 48, "never past the bottom margin"); XCTAssertEqual(Notch.frame(size, on: screen, left: false, along: -1).maxY, 952)
        XCTAssertEqual(Notch.frame(size, on: CGRect(x: 0, y: 0, width: 400, height: 150), left: false, along: 0.5).maxY, 102, "a screen too short keeps it under the top margin")
        let f = CGRect(x: 1466, y: 400, width: 34, height: 58)
        XCTAssertEqual(Notch.hit(f, left: false, reach: 6), CGRect(x: 1460, y: 394, width: 80, height: 70)); XCTAssertTrue(Notch.hit(f, left: false, reach: 6).contains(CGPoint(x: 1500, y: 420)), "the last pixel of the screen counts")
        XCTAssertEqual(Notch.hit(CGRect(x: 0, y: 400, width: 34, height: 58), left: true, reach: 6), CGRect(x: -40, y: 394, width: 80, height: 70))
    }
    func testSettings() throws {
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: Data("{}".utf8)), AppState())
        XCTAssertEqual(try JSONDecoder().decode(AppState.self, from: Data(#"{"left":true,"along":9}"#.utf8)).along, 1)
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString); defer { try? FileManager.default.removeItem(at: dir) }
        let s = Store(folder: dir); var told = 0; s.onChange.append { told += 1 }
        s.update { $0.left = true }; s.update { $0.left = true }; XCTAssertEqual(told, 1); XCTAssertTrue(Store(folder: dir).state.left)
        try Data("oops".utf8).write(to: dir.appendingPathComponent("state.json")); XCTAssertEqual(Store(folder: dir).state, AppState()); XCTAssertTrue(FileManager.default.fileExists(atPath: dir.appendingPathComponent("state.json.damaged").path))
    }
}
