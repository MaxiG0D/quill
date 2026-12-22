import SwiftUI

extension EnvironmentValues {
    /// Ties what opens (an email, the composer) to the row or button it grows out of.
    @Entry var zoomNamespace: Namespace.ID?
}

extension View {
    /// Marks the row or button that something grows out of and shrinks back into.
    func zoomSource(_ id: String, cornerRadius: Double, fill: Color) -> some View {
        modifier(ZoomSource(id: id, cornerRadius: cornerRadius, fill: fill))
    }

    /// Opens this screen out of its `zoomSource`. Without an id, or on the Mac, it opens the system's usual way.
    func zoomsOpen(from id: String?) -> some View {
        modifier(ZoomDestination(id: id))
    }
}

private struct ZoomSource: ViewModifier {
    @Environment(\.zoomNamespace) private var namespace

    let id: String
    let cornerRadius: Double
    let fill: Color

    func body(content: Content) -> some View {
        #if os(iOS)
        if let namespace {
            content.matchedTransitionSource(id: id, in: namespace) { source in
                source
                    .background(fill)
                    .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            }
        } else {
            content
        }
        #else
        content
        #endif
    }
}

private struct ZoomDestination: ViewModifier {
    @Environment(\.zoomNamespace) private var namespace

    let id: String?

    func body(content: Content) -> some View {
        #if os(iOS)
        if let namespace, let id {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
        #else
        content
        #endif
    }
}
