import AppKit

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate {
    private var notch: NotchController?

    func applicationDidFinishLaunching(_ n: Notification) {
        if customData == nil, let id = Bundle.main.bundleIdentifier, NSRunningApplication.runningApplications(withBundleIdentifier: id).contains(where: { $0 != .current }) { NSApp.terminate(nil); return }
        ClaudeModel.shared.start(); notch = NotchController()
    }
}
