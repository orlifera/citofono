import AppKit

// Claude Code runs Citofono at each event of a session and for the status line: then it does that one thing and leaves.
if Commands.run(CommandLine.arguments) { exit(0) }
// `--citofono-setup on` or `off` does what the two switches under Claude Code in the settings do, for a script.
if let i = CommandLine.arguments.firstIndex(of: "--citofono-setup"), let on = CommandLine.arguments.dropFirst(i + 1).first.map({ $0 == "on" }) {
    MainActor.assumeIsolated { ClaudeSettings.shared.setHooks(on); ClaudeSettings.shared.setStatus(on); if let p = ClaudeSettings.shared.problem { print(p) }; print("sessions \(ClaudeSettings.shared.hooked ? "on" : "off"), usage \(ClaudeSettings.shared.status ? "on" : "off")") }
    exit(0)
}

let app = NSApplication.shared
let delegate = MainActor.assumeIsolated { AppDelegate() }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
