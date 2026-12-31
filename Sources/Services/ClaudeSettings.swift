import AppKit
import Observation

/// Claude Code's settings file, and Citofono's lines in it. The file is copied once before the first change.
@MainActor @Observable final class ClaudeSettings {
    static let shared = ClaudeSettings()
    private(set) var hooked = false
    private(set) var status = false
    /// What went wrong the last time, in words for the settings window.
    private(set) var problem: String?
    @ObservationIgnored private let file = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude/settings.json").resolvingSymlinksInPath()
    @ObservationIgnored let binary = Bundle.main.executablePath ?? ""

    init() { check() }
    private func read() throws -> [String: Any] {
        guard FileManager.default.fileExists(atPath: file.path) else { return [:] }
        guard let o = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any] else { throw CocoaError(.fileReadCorruptFile) }
        return o
    }
    func check() { let s = (try? read()) ?? [:]; hooked = Setup.hooked(s, binary: binary); status = Setup.readsStatus(s, binary: binary) }
    private func change(_ edit: ([String: Any]) -> [String: Any]) {
        do {
            let old = try read(), copy = file.deletingLastPathComponent().appendingPathComponent("settings.json.before-citofono")
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            if FileManager.default.fileExists(atPath: file.path), !FileManager.default.fileExists(atPath: copy.path) { try FileManager.default.copyItem(at: file, to: copy) }
            try JSONSerialization.data(withJSONObject: edit(old), options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]).write(to: file, options: .atomic)
            problem = nil
        } catch { problem = "Claude Code's settings could not be changed: \(error.localizedDescription)" }
        check()
    }
    func setHooks(_ on: Bool) { change { on ? Setup.addHooks($0, binary: self.binary) : Setup.removeHooks($0) } }
    func setStatus(_ on: Bool) { change { on ? Setup.wrapStatus($0, binary: self.binary) : Setup.unwrapStatus($0) } }
}
