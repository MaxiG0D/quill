import SwiftUI

/// Carries a newly pinned email from its place in the list to the pinned card at the top.
/// The list itself can only fade a row out of one section and into another.
@MainActor
@Observable
final class PinFlight {
    static let shared = PinFlight()

    /// The email in the air. Its real card stays hidden until it lands.
    private(set) var thread: MailThread?
    private(set) var start = CGRect.zero
    /// Known once the list has laid out the pinned card.
    private(set) var end: CGRect?
    private(set) var landedID: MailThread.ID?
    private(set) var landings = 0

    /// Where each row is on screen. Not observed: it changes with every scrolled frame.
    @ObservationIgnored private var frames: [String: CGRect] = [:]
    @ObservationIgnored private var task: Task<Void, Never>?

    static let duration = 0.42

    func place(_ frame: CGRect?, id: MailThread.ID, isPinned: Bool) {
        frames[Self.key(id, isPinned)] = frame
    }

    /// Call just before the thread is pinned.
    func begin(_ thread: MailThread) {
        guard !thread.isPinned, let from = frames[Self.key(thread.id, false)] else { return }
        task?.cancel()
        let target = Self.key(thread.id, true)
        frames[target] = nil
        var pinned = thread
        pinned.isPinned = true
        start = from
        end = nil
        self.thread = pinned
        task = Task {
            for _ in 0..<8 where frames[target] == nil {
                try? await Task.sleep(for: .milliseconds(16))
            }
            guard !Task.isCancelled else { return }
            // With the pinned card scrolled out of sight, it leaves over the top.
            end = frames[target] ?? from.offsetBy(dx: 0, dy: -(from.maxY + 40))
            try? await Task.sleep(for: .seconds(Self.duration))
            guard !Task.isCancelled else { return }
            withAnimation(Motion.quick) { self.thread = nil }
            landedID = thread.id
            landings += 1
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

/// The email in the air, drawn over the whole window.
struct PinFlightLayer: View {
    private var flight: PinFlight { .shared }

    var body: some View {
        GeometryReader { proxy in
            if let thread = flight.thread {
                let origin = proxy.frame(in: .global).origin
                let isUp = flight.end != nil
                let frame = flight.end ?? flight.start
                MailRow(thread: thread)
                    .environment(\.isOnAccent, true)
                    .padding(.horizontal, Spacing.m)
                    .frame(width: frame.width, height: frame.height)
                    .background(Palette.accentFill, in: .rect(cornerRadius: Radius.large, style: .continuous))
                    .phaseAnimator([false, true, false], trigger: isUp) { row, isLifted in
                        row
                            .scaleEffect(isLifted ? 1.045 : 1)
                            .shadow(color: .black.opacity(isLifted ? 0.28 : 0), radius: 18, y: 10)
                    } animation: { _ in
                        .smooth(duration: PinFlight.duration * 0.45)
                    }
                    .position(x: frame.midX - origin.x, y: frame.midY - origin.y)
                    .animation(.spring(duration: PinFlight.duration * 0.9, bounce: 0.12), value: flight.end)
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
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

    func body(content: Content) -> some View {
        content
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
