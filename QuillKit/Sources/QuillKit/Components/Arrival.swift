import SwiftUI

extension EnvironmentValues {
    /// False while an email opens, then true as it lands: its parts bounce on the change.
    /// Until then everything is already in view, so a slow start never shows a half-empty email.
    @Entry var hasArrived = true
}

extension View {
    /// Bounces up into place as the email lands.
    func arrives(_ index: Int) -> some View {
        modifier(Arrival(index: index))
    }

    /// Pops as the email lands.
    func popsOnArrival() -> some View {
        modifier(ArrivalPop())
    }

    /// Sends a hop through a title, letter by letter, as the email lands.
    func hopsOnArrival() -> some View {
        modifier(LetterArrival())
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
            .animation(.spring(duration: 0.4, bounce: 0.36), value: hasArrived)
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

private struct LetterArrival: ViewModifier {
    @Environment(\.hasArrived) private var hasArrived

    func body(content: Content) -> some View {
        content
            .textRenderer(LetterHop(elapsed: hasArrived ? LetterHop.total : 0))
            .animation(.linear(duration: LetterHop.total), value: hasArrived)
    }
}

/// Draws text with a hop running through its letters.
/// It changes only the drawing, so the title keeps its size and place throughout.
private struct LetterHop: TextRenderer {
    /// From the first letter to the last, however long the title is.
    static let spread = 0.2
    static let hop = 0.36
    static let total = spread + hop

    var elapsed: Double

    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }

    var displayPadding: EdgeInsets {
        EdgeInsets(top: 16, leading: 0, bottom: 8, trailing: 0)
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        guard elapsed > 0, elapsed < Self.total else {
            for line in layout { context.draw(line) }
            return
        }
        let count = layout.reduce(0) { $0 + $1.reduce(0) { $0 + $1.count } }
        let step = min(0.014, Self.spread / Double(max(count, 1)))
        var index = 0
        for line in layout {
            let height = line.typographicBounds.rect.height * 0.36
            for run in line {
                for letter in run {
                    let progress = (elapsed - Double(index) * step) / Self.hop
                    index += 1
                    var copy = context
                    copy.translateBy(x: 0, y: -height * Self.lift(progress))
                    copy.draw(letter)
                }
            }
        }
    }

    /// Up fast, down, a touch past the line, and back to rest.
    private static func lift(_ progress: Double) -> Double {
        guard progress > 0, progress < 1 else { return 0 }
        return 2 * exp(-4 * progress) * sin(2 * .pi * progress)
    }
}
