import SwiftUI

extension EnvironmentValues {
    /// False while an email opens, then true as it lands: its parts settle on the change.
    /// Until then everything is already in view, so a slow start never shows a half-empty email.
    @Entry var hasArrived = true
}

extension View {
    /// Glides up into place as the email lands.
    func arrives(_ index: Int) -> some View {
        modifier(Arrival(index: index))
    }

    /// Pops as the email lands.
    func popsOnArrival() -> some View {
        modifier(ArrivalPop())
    }
}

private struct Arrival: ViewModifier {
    @Environment(\.hasArrived) private var hasArrived

    let index: Int

    func body(content: Content) -> some View {
        content
            // Moves as one piece, whatever loads inside it meanwhile.
            .geometryGroup()
            .offset(y: hasArrived ? 0 : 26 + Double(min(index, 4)) * 14)
            .animation(.smooth(duration: 0.36), value: hasArrived)
    }
}

private struct ArrivalPop: ViewModifier {
    private struct Pose {
        var scale = 1.0
        var angle = 0.0
    }

    @Environment(\.hasArrived) private var hasArrived

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: Pose(), trigger: hasArrived) { mark, pose in
                mark
                    .scaleEffect(pose.scale)
                    .rotationEffect(.degrees(pose.angle))
            } keyframes: { _ in
                KeyframeTrack(\.scale) {
                    LinearKeyframe(1, duration: 0.06)
                    CubicKeyframe(1.22, duration: 0.12)
                    SpringKeyframe(1, duration: 0.36, spring: Spring(duration: 0.3, bounce: 0.5))
                }
                KeyframeTrack(\.angle) {
                    LinearKeyframe(0, duration: 0.06)
                    CubicKeyframe(-10, duration: 0.12)
                    SpringKeyframe(0, duration: 0.36, spring: Spring(duration: 0.3, bounce: 0.5))
                }
            }
    }
}
