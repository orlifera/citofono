import SwiftUI

/// What the controller and the view share: whether the notch is open, and whether it is calling.
@MainActor @Observable final class NotchState {
    var open = false
    /// A moment in which the closed notch swells, when a session starts to ask.
    var calling = false
}

/// One piece of glass that changes size. Both faces are always there, and one fades into the other.
struct NotchView: View {
    let state: NotchState
    let menu: () -> Void
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        let m = ClaudeModel.shared, all = m.sessions, left = store.state.left, open = state.open
        let size = open ? Notch.opened(sessions: all.count) : Notch.closed, edge: Alignment = left ? .leading : .trailing
        let shape = RoundedRectangle(cornerRadius: open ? 26 : 22, style: .continuous)
        ZStack(alignment: edge) {
            ClosedFace(sessions: all, week: m.week).frame(width: Notch.closed.width, height: Notch.closed.height).opacity(open ? 0 : 1).animation(fade(in: !open), value: open).accessibilityHidden(open)
            OpenFace(sessions: all).frame(width: Notch.open, height: Notch.opened(sessions: all.count).height, alignment: .top).opacity(open ? 1 : 0).animation(fade(in: open), value: open).allowsHitTesting(open).accessibilityHidden(!open)
        }
        .frame(width: size.width, height: size.height, alignment: edge)
        .clipShape(shape).glassEffect(.regular, in: shape)
        .scaleEffect(state.calling && !open ? 1.08 : 1, anchor: left ? .leading : .trailing)
        .padding(left ? .leading : .trailing, Notch.gap)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: edge)
        .animation(still ? .easeOut(duration: 0.15) : .smooth(duration: 0.3), value: [open ? 1 : 0, all.count])
        .animation(still ? nil : .bouncy(duration: 0.4), value: state.calling)
        .font(.system(size: 13))
        .overlay { RightClick(action: menu) }
    }
    /// The face that leaves goes at once; the one that arrives waits until the glass has made room for it.
    private func fade(in arrives: Bool) -> Animation { arrives ? .easeOut(duration: 0.18).delay(still ? 0 : 0.17) : .easeOut(duration: 0.08) }
}

/// Claude's own icon, from the app on this Mac, or a spark without it.
private struct ClaudeMark: View {
    let size: CGFloat
    var body: some View {
        Group {
            // The picture has a clear border around the rounded square: a little larger, and the circle cuts inside the colour.
            if let i = ClaudeModel.shared.mark { Image(nsImage: i).resizable().interpolation(.high).scaleEffect(1.32) } else { Image(systemName: "sparkle").font(.system(size: size * 0.6, weight: .semibold)).foregroundStyle(.orange) }
        }.frame(width: size, height: size).clipShape(Circle()).accessibilityHidden(true)
    }
}

/// A ring that fills with a share of a hundred.
private struct Ring: View {
    let used: Double?, width: CGFloat
    var body: some View {
        ZStack {
            Circle().stroke(Ink.track, lineWidth: width)
            if let used { Circle().trim(from: 0, to: max(0.012, used / 100)).stroke(Ink.of(Usage.level(used)), style: StrokeStyle(lineWidth: width, lineCap: .round)).rotationEffect(.degrees(-90)) }
        }.padding(width / 2).animation(.smooth, value: used)
    }
}

// MARK: Closed

/// The week's usage around Claude's icon, its percentage, and a mark when sessions are open.
private struct ClosedFace: View {
    let sessions: [ClaudeSession], week: Usage.Limit?
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        let lead = Notch.lead(sessions)
        VStack(spacing: 5) {
            ZStack { Ring(used: week?.used, width: 4); ClaudeMark(size: 26) }.frame(width: 42, height: 42)
                .overlay(alignment: .topTrailing) { if let lead { StateDot(state: lead, size: 16).offset(x: 4, y: -4).transition(.scale.combined(with: .opacity)) } }
            Text(Usage.percent(week?.used)).font(.system(size: 12, weight: .semibold, design: .rounded)).monospacedDigit().foregroundStyle(week.map { Ink.of(Usage.level($0.used)) } ?? Ink.second).contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore).accessibilityLabel(label)
    }
    private var label: String { [week.map { "This week \(Usage.percent($0.used)) used" } ?? "No usage reading yet", sessions.isEmpty ? "no sessions" : Claude.summary(sessions)].joined(separator: ". ") }
}

/// The state of a session, as a symbol on its colour.
private struct StateDot: View {
    let state: ClaudeSession.State, size: CGFloat
    @Environment(\.accessibilityReduceMotion) private var still
    var body: some View {
        Image(systemName: Ink.symbol(state)).font(.system(size: size * 0.56, weight: .heavy)).foregroundStyle(.white).frame(width: size, height: size).background(Ink.of(state), in: Circle())
            .symbolEffect(.variableColor.iterative, options: .repeating, isActive: state == .working && !still)
            .symbolEffect(.bounce, value: state == .asking ? ClaudeModel.shared.calls : 0)
            .accessibilityHidden(true)
    }
}

// MARK: Open

private struct OpenFace: View {
    let sessions: [ClaudeSession]
    var body: some View {
        let m = ClaudeModel.shared, week = m.week
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                ClaudeMark(size: 34)
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("This week").fontWeight(.semibold); Spacer(minLength: 8)
                        Text(Usage.percent(week?.used)).fontWeight(.semibold).monospacedDigit().foregroundStyle(week.map { Ink.of(Usage.level($0.used)) } ?? Ink.second).contentTransition(.numericText())
                    }
                    ProgressView(value: (week?.used ?? 0) / 100).progressViewStyle(.linear).tint(Ink.of(Usage.level(week?.used ?? 0))).controlSize(.small)
                    Text(note(week, m.hours, now: m.now)).font(.system(size: 11.5)).foregroundStyle(Ink.second).lineLimit(1)
                }
            }
            .padding(.horizontal, 16).frame(height: Notch.head)
            .accessibilityElement(children: .ignore).accessibilityLabel("This week, \(Usage.percent(week?.used)) of the limit used. \(note(week, m.hours, now: m.now))").accessibilityAddTraits(.isHeader)
            if sessions.isEmpty {
                Text(m.recorded ? "No sessions open. Start Claude Code in a terminal and it shows up here." : "Citofono is not following your sessions yet. Right-click here and open Settings to turn it on.")
                    .font(.system(size: 12)).foregroundStyle(Ink.second).fixedSize(horizontal: false, vertical: true).padding(.horizontal, 16).frame(height: Notch.row, alignment: .top)
            }
            ForEach(sessions.prefix(Notch.most)) { s in SessionRow(session: s) }
            if sessions.count > Notch.most { Text("and \(sessions.count - Notch.most) more").font(.system(size: 12)).foregroundStyle(Ink.second).padding(.horizontal, 16).frame(height: 28) }
        }
    }
    private func note(_ week: Usage.Limit?, _ hours: Usage.Limit?, now: Date) -> String {
        guard let week else { return "Arrives with the next message in a session" }
        let r = Usage.resets(week.ends, now: now)
        return [r.isEmpty ? nil : r.prefix(1).uppercased() + r.dropFirst(), hours.map { "5 hours \(Usage.percent($0.used))" }].compactMap { $0 }.joined(separator: " · ")
    }
}

/// One session: the icon of the app it runs in with its state on the corner, the project, what it is doing, and how full its context is.
private struct SessionRow: View {
    let session: ClaudeSession
    @State private var hover = false
    var body: some View {
        let m = ClaudeModel.shared, s = session, context = m.context(s), ago = Claude.ago(s.since, now: m.now)
        Button { m.show(s) } label: {
            HStack(spacing: 11) {
                ZStack(alignment: .bottomTrailing) {
                    if let i = m.icon(s) { Image(nsImage: i).resizable().frame(width: 30, height: 30) } else { Image(systemName: "terminal.fill").font(.system(size: 16)).foregroundStyle(Ink.second).frame(width: 30, height: 30) }
                    StateDot(state: s.state, size: 14).offset(x: 4, y: 3)
                }.accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(s.name).fontWeight(.medium)
                    Text([Claude.says(s.state), ago.isEmpty ? nil : ago, s.first].compactMap { $0 }.joined(separator: " · ")).font(.system(size: 11.5)).foregroundStyle(Ink.second)
                }.lineLimit(1)
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Usage.percent(context)).fontWeight(.semibold).monospacedDigit().foregroundStyle(context.map { Ink.of(Usage.level($0)) } ?? Ink.second)
                    Text("context").font(.system(size: 10.5)).foregroundStyle(Ink.second)
                }.accessibilityElement(children: .ignore).accessibilityLabel(context.map { "context \(Usage.percent($0)) full" } ?? "context not known yet")
            }
            .padding(.horizontal, 10).frame(height: Notch.row - 4)
            .background(hover ? Ink.hover : .clear, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain).padding(.horizontal, 6).frame(height: Notch.row)
        .onHover { hover = $0 }.animation(.easeOut(duration: 0.12), value: hover)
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
