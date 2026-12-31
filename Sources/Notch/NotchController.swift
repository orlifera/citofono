import AppKit
import ServiceManagement
import SwiftUI

/// The window of the notch: as large as the open notch, clear, and deaf to the mouse except while the pointer is on the
/// black shape, so that it never takes a click meant for the window beside it.
@MainActor final class NotchController: NSObject {
    private let panel: NSPanel, state = NotchState()
    private var left: Date?, entered: Date?, calls = 0, ticks = 0, covered = false

    override init() {
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false; panel.level = .statusBar; panel.ignoresMouseEvents = true
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle] // not over a full screen app
        panel.isReleasedWhenClosed = false; panel.hidesOnDeactivate = false; panel.setAccessibilityLabel("Citofono")
        panel.contentView = NSHostingView(rootView: NotchView(state: state, menu: { [weak self] in self?.menu() }))
        place(); panel.orderFrontRegardless(); FixedSpace.pin(panel)
        #if DEBUG
        // For pictures: CITOFONO_OPEN keeps the notch open, wherever the pointer is.
        if ProcessInfo.processInfo.environment["CITOFONO_OPEN"] != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.state.open = true }; return }
        if ProcessInfo.processInfo.environment["CITOFONO_SAMPLE"] != nil { return }
        #endif
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in MainActor.assumeIsolated { self?.place() } }
        store.onChange.append { [weak self] in self?.place() }
        // Looking at the pointer a few times a second costs nothing measurable, and needs no permission.
        let t = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.follow() } }; RunLoop.main.add(t, forMode: .common)
    }
    private var screen: CGRect { (NSScreen.screens.first ?? NSScreen.main)?.frame ?? .zero }
    /// The window covers the largest notch there can be, ears included, wherever it sits along the edge.
    private func place() {
        let most = Notch.opened(sessions: Notch.most + 1), f = Notch.frame(most, on: screen, left: store.state.left, along: store.state.along)
        panel.setFrame(f.insetBy(dx: 0, dy: -Notch.ear), display: true)
    }
    /// The black shape right now, on the screen. It grows from the middle of the window.
    private func shape(open: Bool) -> CGRect {
        let n = ClaudeModel.shared.sessions.count, s = open ? Notch.opened(sessions: n) : Notch.closed(sessions: n), w = panel.frame
        return CGRect(x: store.state.left ? w.minX : w.maxX - s.width, y: w.midY - s.height / 2, width: s.width, height: s.height)
    }
    private func follow() {
        let m = ClaudeModel.shared, down = NSEvent.pressedMouseButtons != 0
        var at = NSEvent.mouseLocation
        #if DEBUG
        // For trials: CITOFONO_POINTER=x,y stands in for the pointer; the file named by CITOFONO_REPORT says what happened.
        if let p = ProcessInfo.processInfo.environment["CITOFONO_POINTER"]?.split(separator: ",").compactMap({ Double($0) }), p.count == 2 { at = CGPoint(x: p[0], y: p[1]) }
        if let r = ProcessInfo.processInfo.environment["CITOFONO_REPORT"] { try? "open \(state.open) deaf \(panel.ignoresMouseEvents) covered \(covered) tab \(shape(open: false))".write(toFile: r, atomically: true, encoding: .utf8) }
        #endif
        // A full screen app has the display to itself.
        ticks += 1; if ticks % 6 == 1 { let c = FixedSpace.fullScreen; if c != covered { covered = c; panel.alphaValue = c ? 0 : 1; if c { close() } } }
        if covered { return }
        if m.calls != calls { calls = m.calls; if !state.open { state.calling = true; DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in self?.state.calling = false } } }
        if !state.open {
            // Not during a drag along the edge, and not for a pointer that only passes: it has to stay a moment.
            guard !down, Notch.hit(shape(open: false), left: store.state.left, reach: 6).contains(at) else { entered = nil; return }
            if let e = entered { if Date.now.timeIntervalSince(e) >= 0.12 { state.open = true; state.calling = false; left = nil; entered = nil; panel.ignoresMouseEvents = false } } else { entered = .now }
        } else if Notch.hit(shape(open: true), left: store.state.left, reach: 14).contains(at) || down { left = nil }
        else if let l = left { if Date.now.timeIntervalSince(l) > 0.28 { close() } }
        else { left = .now }
    }
    private func close() { state.open = false; left = nil; entered = nil; panel.ignoresMouseEvents = true }

    // MARK: Menu

    private func menu() {
        let m = NSMenu(), s = store.state
        func add(_ title: String, _ on: Bool, _ action: Selector) { let i = NSMenuItem(title: title, action: action, keyEquivalent: ""); i.target = self; i.state = on ? .on : .off; m.addItem(i) }
        add("On the Left Edge", s.left, #selector(toLeft)); add("On the Right Edge", !s.left, #selector(toRight)); m.addItem(.separator())
        add("Near the Top", s.along < 0.34, #selector(toTop)); add("In the Middle", s.along >= 0.34 && s.along <= 0.66, #selector(toMiddle)); add("Near the Bottom", s.along > 0.66, #selector(toBottom)); m.addItem(.separator())
        add("Open at Login", SMAppService.mainApp.status == .enabled, #selector(login)); m.addItem(.separator())
        add("Quit Citofono", false, #selector(quit))
        m.popUp(positioning: nil, at: NSEvent.mouseLocation, in: nil)
    }
    @objc private func toLeft() { store.update { $0.left = true } }
    @objc private func toRight() { store.update { $0.left = false } }
    @objc private func toTop() { store.update { $0.along = 0.18 } }
    @objc private func toMiddle() { store.update { $0.along = 0.5 } }
    @objc private func toBottom() { store.update { $0.along = 0.82 } }
    @objc private func login() { if SMAppService.mainApp.status == .enabled { try? SMAppService.mainApp.unregister() } else { try? SMAppService.mainApp.register() } }
    @objc private func quit() { NSApp.terminate(nil) }
}
