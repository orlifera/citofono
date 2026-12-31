import Darwin
import Foundation

/// What Citofono does when Claude Code runs it, instead of opening: `--citofono-hook` at each event of a session,
/// `--citofono-status` each time a status line is drawn. Both read the event from standard input, write one small
/// file, and never print an error: nothing here may get in the way of a session.
enum Commands {
    static let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("Citofono", isDirectory: true)
    static let sessions = support.appendingPathComponent("Sessions", isDirectory: true), readings = support.appendingPathComponent("Status", isDirectory: true)

    /// True if the arguments were a command, which has then been carried out.
    static func run(_ args: [String]) -> Bool {
        if args.contains(Setup.hook) { hook(); return true }
        if let i = args.firstIndex(of: Setup.status) { status(then: args.dropFirst(i + 1).first); return true }
        return false
    }
    private static func input(limit: Int = 1_048_576) -> Data {
        var all = Data(), block = [UInt8](repeating: 0, count: 65_536)
        while all.count < limit { let n = read(0, &block, block.count); if n < 0 && errno == EINTR { continue }; if n <= 0 { break }; all.append(block, count: n) }
        return all
    }
    private static func write(_ d: Data, to url: URL) {
        try? FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let tmp = url.deletingLastPathComponent().appendingPathComponent(".\(url.lastPathComponent).\(getpid()).tmp")
        guard (try? d.write(to: tmp)) != nil else { return }
        if rename(tmp.path, url.path) != 0 { unlink(tmp.path) }
    }

    private static func hook() {
        guard let e = Hook.Event.read(input()) else { return }
        // Claude Code itself is a few parents up: the hook runs in a shell that it started.
        var pid = getppid(), at: pid_t? = pid
        for _ in 0..<4 { guard let p = at else { break }; if let n = Processes.name(p), n == "claude" || n == "node" { pid = p; break }; at = Processes.parent(p) }
        guard pid > 1 else { return }
        // No app and no terminal: a session that a program runs for itself, which nobody is waiting on.
        let app = ProcessInfo.processInfo.environment["__CFBundleIdentifier"].flatMap { $0.isEmpty ? nil : $0 }
        if app == nil && !Processes.hasTerminal(pid) { return }
        try? FileManager.default.createDirectory(at: sessions, withIntermediateDirectories: true)
        // Two events of one session can come at the same moment: one at a time.
        let lock = open(sessions.appendingPathComponent(".lock").path, O_CREAT | O_RDWR, 0o600); guard lock >= 0, flock(lock, LOCK_EX) == 0 else { return }
        defer { flock(lock, LOCK_UN); close(lock) }
        let file = sessions.appendingPathComponent(e.id + ".json"), old = (try? Data(contentsOf: file)).flatMap(SessionFile.read)
        if let s = Hook.apply(e, to: old, app: app, pid: pid, now: .now) { if s != old { write(s.data, to: file) } } else { unlink(file.path) }
    }

    private static func status(then command: String?) {
        let all = input()
        if let r = Setup.reading(all, now: .now) { write(r.data, to: readings.appendingPathComponent(r.id + ".json")) }
        guard let command, !command.isEmpty else {
            let o = (try? JSONSerialization.jsonObject(with: all)) as? [String: Any]
            print(Setup.line(model: (o?["model"] as? [String: Any])?["display_name"] as? String, context: ((o?["context_window"] as? [String: Any])?["used_percentage"] as? NSNumber)?.doubleValue)); return
        }
        // The status line that was there before draws as it always did, from the same input.
        let p = Process(), pipe = Pipe(); p.executableURL = URL(fileURLWithPath: "/bin/sh"); p.arguments = ["-c", command]; p.standardInput = pipe
        guard (try? p.run()) != nil else { return }
        signal(SIGPIPE, SIG_IGN); try? pipe.fileHandleForWriting.write(contentsOf: all); try? pipe.fileHandleForWriting.close(); p.waitUntilExit()
    }
}

/// What the system says about a process.
enum Processes {
    private static func info(_ pid: pid_t) -> kinfo_proc? {
        guard pid > 0 else { return nil }
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid], k = kinfo_proc(), n = MemoryLayout<kinfo_proc>.stride
        return sysctl(&mib, 4, &k, &n, nil, 0) == 0 && n >= MemoryLayout<kinfo_proc>.stride && k.kp_proc.p_pid == pid ? k : nil
    }
    static func parent(_ pid: pid_t) -> pid_t? { info(pid).map(\.kp_eproc.e_ppid).flatMap { $0 > 0 ? $0 : nil } }
    static func name(_ pid: pid_t) -> String? {
        guard var k = info(pid) else { return nil }
        return withUnsafePointer(to: &k.kp_proc.p_comm) { $0.withMemoryRebound(to: CChar.self, capacity: Int(MAXCOMLEN) + 1) { String(cString: $0) } }
    }
    static func hasTerminal(_ pid: pid_t) -> Bool { info(pid).map { $0.kp_eproc.e_tdev != -1 } ?? false }
    static func alive(_ pid: pid_t) -> Bool { info(pid).map { $0.kp_proc.p_stat != SZOMB } ?? false }
}
