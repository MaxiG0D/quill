import SwiftUI

/// Carries a newly pinned email from its place in the list up to the pinned card.
/// The list itself can only fade a row out of one section and into another.
@MainActor
@Observable
final class PinFlight {
    static let shared = PinFlight()

    /// The email in the air. Its real row holds the space, empty, until it lands.
    private(set) var thread: MailThread?
    private(set) var start = CGRect.zero
    /// Known once the list has laid out the pinned row.
    private(set) var end: CGRect?
    private(set) var landedID: MailThread.ID?
    private(set) var landings = 0

    /// Where each row is on screen. Not observed: it changes with every scrolled frame.
    @ObservationIgnored private var frames: [String: CGRect] = [:]
    @ObservationIgnored private var task: Task<Void, Never>?

    static let duration = 0.36

    func isLifting(_ id: MailThread.ID) -> Bool {
        thread?.id == id
    }

    func place(_ frame: CGRect?, id: MailThread.ID, isPinned: Bool) {
        let key = Self.key(id, isPinned)
        frames[key] = frame
        // The list may still be moving: the email heads for where its row is now.
        if isPinned, let frame, isLifting(id), end != nil, end != frame { end = frame }
    }

    /// Pins a thread, lifting its row to the top when the list shows it.
    /// - Parameter delay: How long to wait for what covers the list, such as a menu, to leave.
    func pin(_ thread: MailThread, after delay: Duration = .zero, toggle: @escaping @MainActor () -> Void) {
        guard !thread.isPinned, frames[Self.key(thread.id, false)] != nil else {
            toggle()
            return
        }
        task?.cancel()
        self.thread = nil
        // On its own, so a second pin cancels the flight but never the pinning.
        Task {
            if delay > .zero { try? await Task.sleep(for: delay) }
            lift(thread)
            toggle()
        }
    }

    private func lift(_ thread: MailThread) {
        guard let from = frames[Self.key(thread.id, false)] else { return }
        let target = Self.key(thread.id, true)
        frames[target] = nil
        var pinned = thread
        pinned.isPinned = true
        start = from
        end = nil
        landedID = nil
        self.thread = pinned
        task = Task {
            for _ in 0..<8 where frames[target] == nil {
                try? await Task.sleep(for: .milliseconds(16))
            }
            guard !Task.isCancelled else { return }
            // With the pinned card scrolled out of sight, it leaves over the top.
            end = frames[target] ?? from.offsetBy(dx: 0, dy: -(from.maxY + 160))
            try? await Task.sleep(for: .seconds(Self.duration))
            guard !Task.isCancelled else { return }
            landedID = thread.id
            landings += 1
            // The spring comes to rest before the real row takes over, so the swap can't be seen.
            try? await Task.sleep(for: .milliseconds(140))
            guard !Task.isCancelled else { return }
            self.thread = nil
        }
    }

    private static func key(_ id: MailThread.ID, _ isPinned: Bool) -> String {
        isPinned ? "\(id)|pinned" : id
    }
}

extension View {
    /// Reports where a list row is, so pinning can lift it from there.
    func pinFlightRow(_ id: MailThread.ID, isPinned: Bool) -> some View {
        onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            PinFlight.shared.place(frame, id: id, isPinned: isPinned)
        }
        .onDisappear {
            PinFlight.shared.place(nil, id: id, isPinned: isPinned)
        }
    }

    /// Drops the pin into the card once its email has landed.
    func dropsWhenPinned(_ id: MailThread.ID) -> some View {
        modifier(PinDrop(id: id))
    }
}

/// The email in the air, drawn over the whole window. It is the pinned card itself, opening as it climbs.
struct PinFlightLayer: View {
    private var flight: PinFlight { .shared }

    var body: some View {
        GeometryReader { proxy in
            if let thread = flight.thread {
                let origin = proxy.frame(in: .global).origin
                let frame = flight.end ?? flight.start
                PinnedCard(thread: thread)
                    .environment(\.isOnAccent, true)
                    .padding(ThreadListRow.insets)
                    .frame(width: frame.width, height: frame.height, alignment: .top)
                    .background(Palette.accentFill)
                    .clipShape(.rect(cornerRadius: Radius.large, style: .continuous))
                    .phaseAnimator([false, true, false], trigger: flight.end != nil) { row, isLifted in
                        row
                            .scaleEffect(isLifted ? 1.04 : 1)
                            .shadow(color: .black.opacity(isLifted ? 0.28 : 0), radius: 18, y: 10)
                    } animation: { _ in
                        .smooth(duration: PinFlight.duration * 0.5)
                    }
                    .position(x: frame.midX - origin.x, y: frame.midY - origin.y)
                    .animation(.spring(duration: PinFlight.duration * 0.9, bounce: 0.14), value: flight.end)
                    // Solid from its first frame: a fade would show the list moving through it.
                    .transition(.identity)
                    .id(thread.id)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct PinDrop: ViewModifier {
    private struct Pose {
        var y = 0.0
        var angle = 0.0
        var scale = 1.0
        var squash = 1.0
    }

    @State private var drops = 0

    let id: MailThread.ID

    /// Out of sight until its email lands.
    private var isWaiting: Bool {
        PinFlight.shared.isLifting(id) && PinFlight.shared.landedID != id
    }

    func body(content: Content) -> some View {
        content
            .opacity(isWaiting ? 0 : 1)
            .keyframeAnimator(initialValue: Pose(), trigger: drops) { pin, pose in
                pin
                    .scaleEffect(x: pose.scale, y: pose.scale * pose.squash, anchor: .bottom)
                    .rotationEffect(.degrees(pose.angle), anchor: .bottom)
                    .offset(y: pose.y)
            } keyframes: { _ in
                KeyframeTrack(\.y) {
                    MoveKeyframe(-30)
                    CubicKeyframe(0, duration: 0.18)
                }
                KeyframeTrack(\.angle) {
                    MoveKeyframe(24)
                    CubicKeyframe(0, duration: 0.18)
                    CubicKeyframe(-9, duration: 0.08)
                    CubicKeyframe(0, duration: 0.12)
                }
                KeyframeTrack(\.scale) {
                    MoveKeyframe(1.7)
                    CubicKeyframe(1, duration: 0.18)
                }
                KeyframeTrack(\.squash) {
                    LinearKeyframe(1, duration: 0.16)
                    CubicKeyframe(0.72, duration: 0.05)
                    SpringKeyframe(1, duration: 0.2, spring: Spring(duration: 0.2, bounce: 0.4))
                }
            }
            .onChange(of: PinFlight.shared.landings) {
                if PinFlight.shared.landedID == id { drops += 1 }
            }
    }
}
