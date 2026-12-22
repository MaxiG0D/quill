import SwiftUI

extension EnvironmentValues {
    /// False while an email opens, then true as it lands: its messages settle on the change.
    /// Until then everything is already in view, so a slow start never shows a half-empty email.
    @Entry var hasArrived = true
}

extension View {
    /// Glides up into place as the email lands.
    func arrives(_ index: Int) -> some View {
        modifier(Arrival(index: index))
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
