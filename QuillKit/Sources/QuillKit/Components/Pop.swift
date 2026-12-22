import SwiftUI

/// Spins and springs a small mark into place.
struct PopTransition: Transition {
    var turn = -110.0

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .scaleEffect(phase.isIdentity ? 1 : 0.2)
            .rotationEffect(.degrees(phase == .willAppear ? turn : 0))
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

extension View {
    /// Throws a ring of small diamonds from the leading star when `isStarred` turns on.
    func starBurst(when isStarred: Bool, color: Color) -> some View {
        modifier(StarBurst(isStarred: isStarred, color: color))
    }

    /// Eases content up into place as a screen opens, one piece after the other.
    func rises(_ index: Int) -> some View {
        modifier(Rise(index: index))
    }
}

private struct StarBurst: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var count = 0

    let isStarred: Bool
    let color: Color

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .leading) {
                // Only there once a star has been set, so rows at rest carry nothing extra.
                if count > 0 {
                    SparkRing(color: color)
                        .id(count)
                        .frame(width: 14, height: 14)
                }
            }
            .onChange(of: isStarred) { _, starred in
                if starred && !reduceMotion { count += 1 }
            }
    }
}

private struct SparkRing: View {
    private struct Pose {
        var reach = 0.0
        var scale = 0.0
        var turn = 45.0
    }

    @State private var hasStarted = false

    let color: Color

    var body: some View {
        ZStack {
            ForEach(0..<8, id: \.self) { index in
                let angle = Double(index) * .pi / 4 + 0.3
                let radius = index.isMultiple(of: 2) ? 15.0 : 22.0
                RoundedRectangle(cornerRadius: 1.2, style: .continuous)
                    .fill(color)
                    .frame(width: 5, height: 5)
                    .keyframeAnimator(initialValue: Pose(), trigger: hasStarted) { spark, pose in
                        spark
                            .rotationEffect(.degrees(pose.turn))
                            .scaleEffect(pose.scale)
                            .offset(x: cos(angle) * radius * pose.reach, y: sin(angle) * radius * pose.reach)
                    } keyframes: { _ in
                        KeyframeTrack(\.reach) {
                            LinearKeyframe(0, duration: 0.07)
                            CubicKeyframe(0.8, duration: 0.2)
                            CubicKeyframe(1, duration: 0.3)
                        }
                        KeyframeTrack(\.scale) {
                            LinearKeyframe(0, duration: 0.07)
                            CubicKeyframe(1.15, duration: 0.18)
                            CubicKeyframe(0, duration: 0.32)
                        }
                        KeyframeTrack(\.turn) {
                            LinearKeyframe(200, duration: 0.57)
                        }
                    }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { hasStarted = true }
    }
}

private struct Rise: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasRisen = false

    let index: Int

    func body(content: Content) -> some View {
        content
            .offset(y: hasRisen || reduceMotion ? 0 : 30)
            .onAppear {
                withAnimation(Motion.land.delay(0.06 + Double(min(index, 3)) * 0.045)) { hasRisen = true }
            }
    }
}
