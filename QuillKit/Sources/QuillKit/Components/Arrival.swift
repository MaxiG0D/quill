import SwiftUI

extension EnvironmentValues {
    /// False for the instant an email opens, then true: its parts spring into place on the change.
    @Entry var hasArrived = true
}

extension View {
    /// Rides up into place as the email opens. It only moves, so the opening screen is never blank.
    func arrives(_ index: Int) -> some View {
        modifier(Arrival(index: index))
    }

    /// Pops in as the email opens.
    func popsOnArrival() -> some View {
        modifier(ArrivalPop())
    }

    /// Springs a title up letter by letter as the email opens.
    func lettersArrive() -> some View {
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
            .offset(y: hasArrived ? 0 : 44 + Double(min(index, 4)) * 22)
            .animation(.spring(duration: 0.42, bounce: 0.28).delay(0.03), value: hasArrived)
    }
}

private struct ArrivalPop: ViewModifier {
    @Environment(\.hasArrived) private var hasArrived

    func body(content: Content) -> some View {
        content
            .scaleEffect(hasArrived ? 1 : 0.4)
            .rotationEffect(.degrees(hasArrived ? 0 : -24))
            .animation(Motion.pop.delay(0.14), value: hasArrived)
    }
}

private struct LetterArrival: ViewModifier {
    @Environment(\.hasArrived) private var hasArrived

    func body(content: Content) -> some View {
        content
            .textRenderer(LetterRise(elapsed: hasArrived ? LetterRise.total : 0))
            .animation(.linear(duration: LetterRise.total), value: hasArrived)
    }
}

/// Draws text with each letter springing up a beat after the one before.
/// It changes only the drawing, so the title keeps its size and place throughout.
private struct LetterRise: TextRenderer {
    static let start = 0.06
    /// From the first letter to the last, however long the title is.
    static let spread = 0.18
    static let settle = 0.46
    static let total = start + spread + settle

    private static let spring = Spring(duration: 0.34, bounce: 0.38)

    var elapsed: Double

    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }

    var displayPadding: EdgeInsets {
        EdgeInsets(top: 12, leading: 0, bottom: 28, trailing: 0)
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        guard elapsed < Self.total else {
            for line in layout { context.draw(line) }
            return
        }
        let count = layout.reduce(0) { $0 + $1.reduce(0) { $0 + $1.count } }
        let step = min(0.014, Self.spread / Double(max(count, 1)))
        var index = 0
        for line in layout {
            let rise = line.typographicBounds.rect.height * 0.7
            for run in line {
                for letter in run {
                    let time = elapsed - Self.start - Double(index) * step
                    index += 1
                    guard time > 0 else { continue }
                    var copy = context
                    copy.opacity = min(time / 0.09, 1)
                    copy.translateBy(x: 0, y: (1 - Self.spring.value(target: 1.0, time: time)) * rise)
                    copy.draw(letter)
                }
            }
        }
    }
}
