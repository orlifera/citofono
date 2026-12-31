import AppKit
import ServiceManagement
import SwiftUI

/// The settings window. Citofono has no Dock icon, so it comes forward by itself when asked for.
@MainActor enum SettingsWindow {
    private static var window: NSWindow?
    static func show() {
        if window == nil {
            let w = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 460, height: 520), styleMask: [.titled, .closable], backing: .buffered, defer: false)
            w.title = "Citofono Settings"; w.isReleasedWhenClosed = false; w.contentView = NSHostingView(rootView: SettingsView()); w.center(); window = w
        }
        ClaudeSettings.shared.check(); NSApp.activate(ignoringOtherApps: true); window?.makeKeyAndOrderFront(nil)
    }
}

private struct SettingsView: View {
    @State private var login = SMAppService.mainApp.status == .enabled
    private func setting<T>(_ k: WritableKeyPath<AppState, T>) -> Binding<T> { Binding(get: { store.state[keyPath: k] }, set: { v in store.update { $0[keyPath: k] = v } }) }
    var body: some View {
        let c = ClaudeSettings.shared
        Form {
            Section("Notch") {
                Picker("Edge of the screen", selection: setting(\.left)) { Text("Left").tag(true); Text("Right").tag(false) }.pickerStyle(.segmented)
                Picker("Height", selection: Binding(get: { store.state.along < 0.34 ? 0.18 : store.state.along > 0.66 ? 0.82 : 0.5 }, set: { v in store.update { $0.along = v } })) { Text("Top").tag(0.18); Text("Middle").tag(0.5); Text("Bottom").tag(0.82) }.pickerStyle(.segmented)
                Toggle("Open at login", isOn: Binding(get: { login }, set: { on in try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister(); login = SMAppService.mainApp.status == .enabled }))
            }
            Section("When Claude asks you something") {
                Toggle("Send a notification", isOn: setting(\.notify))
                Toggle("Open the notch by itself", isOn: setting(\.opens))
            }
            Section {
                LabeledContent { Button(c.hooked ? "Turn Off" : "Turn On") { c.setHooks(!c.hooked) } } label: {
                    Text("Follow the sessions"); Text(c.hooked ? "Claude Code tells Citofono when a session starts, works, asks and ends." : "Off. Citofono shows no sessions of its own.")
                }
                LabeledContent { Button(c.status ? "Turn Off" : "Turn On") { c.setStatus(!c.status) } } label: {
                    Text("Read usage and context"); Text(c.status ? "Citofono keeps the numbers each time a status line is drawn. Your status line looks as before." : "Off. The week's usage and the context of the sessions stay empty.")
                }
                if let p = c.problem { Text(p).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true) }
            } header: { Text("Claude Code") } footer: {
                Text("Both add a line of Citofono's to ~/.claude/settings.json, and Turn Off takes it out again. The file is copied to settings.json.before-citofono before the first change. Sessions that are already open show up at their next message.")
                    .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            }
        }.formStyle(.grouped).frame(width: 460).fixedSize(horizontal: false, vertical: true)
    }
}
