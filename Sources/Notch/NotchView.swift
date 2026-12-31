import SwiftUI

/// What the controller and the view share: whether the notch is open, and whether it is calling.
@MainActor @Observable final class NotchState {
    var open = false
    /// A moment in which the closed notch leans out, when a session starts to ask.
    var calling = false
}

struct NotchView: View {
    let state: NotchState
    let menu: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still
    @Namespace private var space

    var body: some View {
        let m = ClaudeModel.shared, all = m.sessions, left = store.state.left, lead = Notch.lead(all)
        var size = state.open ? Notch.opened(sessions: all.count) : Notch.closed(sessions: all.count)
        let _ = { if state.calling && !state.open { size.width += 10 } }()
        ZStack(alignment: .topTrailing) {
            NotchShape(radius: state.open ? 22 : 13).fill(Ink.surface).overlay(NotchShape(radius: state.open ? 22 : 13).stroke(Ink.line, lineWidth: 1)) // the line keeps its outline on a dark window
            Group { if state.open { list(all, lead) } else { tab(all, lead) } }
                .padding(.vertical, Notch.ear).scaleEffect(x: left ? -1 : 1) // the shape is mirrored for the left edge, its content is not
        }
        .frame(width: size.width, height: size.height + 2 * Notch.ear)
        .clipShape(NotchShape(radius: state.open ? 22 : 13)) // while it grows, the rows stay inside the black
        .scaleEffect(x: left ? -1 : 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: left ? .leading : .trailing)
        .animation(still ? .easeOut(duration: 0.12) : .spring(duration: 0.38, bounce: 0.16), value: state.open)
        .animation(still ? nil : .spring(duration: 0.3, bounce: 0.3), value: state.calling)
        .animation(still ? nil : .spring(duration: 0.35, bounce: 0.1), value: all.count)
        .foregroundStyle(Ink.text).font(.system(size: 13))
        .accessibilityElement(children: .contain).accessibilityLabel(all.isEmpty ? "Claude Code: no sessions" : Claude.summary(all))
        .overlay { RightClick(action: menu) }
    }

    // MARK: Closed

    @ViewBuilder private func tab(_ all: [ClaudeSession], _ lead: ClaudeSession.State?) -> some View {
        if let lead {
            VStack(spacing: 5) {
                mark(lead, size: 15).matchedGeometryEffect(id: "mark", in: space)
                if all.count > 1 { Text("\(all.count)").font(.system(size: 11, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(Ink.second) }
            }.frame(maxWidth: .infinity, maxHeight: .infinity).transition(.opacity)
        }
    }
    private func mark(_ s: ClaudeSession.State, size: CGFloat) -> some View {
        Image(systemName: Ink.symbol(s)).font(.system(size: size, weight: .bold)).foregroundStyle(Ink.of(s)).frame(width: size + 5, height: size + 5)
            .symbolEffect(.variableColor.iterative, options: .repeating, isActive: s == .working && !still)
            .symbolEffect(.bounce, value: s == .asking ? ClaudeModel.shared.calls : 0)
            .accessibilityHidden(true)
    }

    // MARK: Open

    private func list(_ all: [ClaudeSession], _ lead: ClaudeSession.State?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 9) {
                if let lead { mark(lead, size: 15).matchedGeometryEffect(id: "mark", in: space) }
                Text(heading(all)).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 0)
            }.padding(.horizontal, 16).frame(height: Notch.head).accessibilityAddTraits(.isHeader)
            if all.isEmpty {
                Text(ClaudeModel.shared.recorded ? "Start Claude Code in a terminal and it shows up here." : "Nothing on this Mac records sessions yet. Citofono reads the files that Grafite's hooks keep.")
                    .font(.system(size: 12)).foregroundStyle(Ink.second).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).frame(height: Notch.row, alignment: .top)
            }
            ForEach(all.prefix(Notch.most)) { s in SessionRow(session: s) }
            if all.count > Notch.most { Text("and \(all.count - Notch.most) more").font(.system(size: 12)).foregroundStyle(Ink.second).padding(.horizontal, 16).frame(height: 30) }
            Spacer(minLength: 0)
        }.frame(width: Notch.open).transition(.opacity.animation(.easeOut(duration: 0.18).delay(still ? 0 : 0.08)))
    }
    private func heading(_ all: [ClaudeSession]) -> String {
        if all.isEmpty { return "No sessions open" }
        let n = Claude.count(all, .asking), w = Claude.count(all, .working)
        return n > 0 ? (n == 1 ? "1 session asks you" : "\(n) sessions ask you") : w > 0 ? (w == 1 ? "1 session working" : "\(w) sessions working") : (all.count == 1 ? "1 session waits for you" : "\(all.count) sessions wait for you")
    }
}

/// One session: the icon of the app it runs in with its state on the corner, the project, what it was asked, and for how long.
private struct SessionRow: View {
    let session: ClaudeSession
    @State private var hover = false
    @State private var pressed = false
    var body: some View {
        let m = ClaudeModel.shared, s = session
        Button { m.show(s) } label: {
            HStack(spacing: 10) {
                ZStack(alignment: .bottomTrailing) {
                    if let i = m.icon(s) { Image(nsImage: i).resizable().frame(width: 28, height: 28) } else { Image(systemName: "terminal.fill").font(.system(size: 15)).foregroundStyle(Ink.second).frame(width: 28, height: 28) }
                    Image(systemName: Ink.symbol(s.state)).font(.system(size: 8, weight: .heavy)).foregroundStyle(.black).frame(width: 14, height: 14).background(Ink.of(s.state), in: Circle()).overlay(Circle().stroke(Ink.surface, lineWidth: 1.5)).offset(x: 4, y: 3)
                }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.name).fontWeight(.medium)
                    Text(s.first.map { "\(Claude.says(s.state)) · \($0)" } ?? Claude.says(s.state)).font(.system(size: 11.5)).foregroundStyle(s.state == .asking ? Ink.of(.asking) : Ink.second)
                }.lineLimit(1)
                Spacer(minLength: 6)
                Text(Claude.ago(s.since, now: m.now)).font(.system(size: 11.5)).monospacedDigit().foregroundStyle(Ink.second)
            }
            .padding(.horizontal, 10).frame(height: Notch.row - 4)
            .background(Ink.hover.opacity(pressed ? 1.6 : hover ? 1 : 0), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).padding(.horizontal, 6).frame(height: Notch.row)
        .onHover { hover = $0 }.simultaneousGesture(DragGesture(minimumDistance: 0).onChanged { _ in pressed = true }.onEnded { _ in pressed = false })
        .animation(.easeOut(duration: 0.12), value: hover)
        .accessibilityElement(children: .combine).accessibilityHint("Brings its window forward").help("Bring \(s.name) forward")
    }
}

/// A right click anywhere on the notch opens its menu. Other clicks go through to the rows.
private struct RightClick: NSViewRepresentable {
    let action: () -> Void
    func makeNSView(context: Context) -> NSView { let v = Catcher(); v.action = action; return v }
    func updateNSView(_ v: NSView, context: Context) { (v as? Catcher)?.action = action }
    final class Catcher: NSView {
        var action: () -> Void = {}
        override func hitTest(_ p: NSPoint) -> NSView? { NSApp.currentEvent?.type == .rightMouseDown ? self : nil }
        override func rightMouseDown(with e: NSEvent) { action() }
    }
}
