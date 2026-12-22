import SwiftUI

extension EnvironmentValues {
    /// Ties an open email to the row it grows out of.
    @Entry var zoomNamespace: Namespace.ID?
}

extension View {
    /// Marks the row that an email grows out of and shrinks back into.
    /// It hides the list row settings under it, such as the insets, so set those after it.
    func zoomSource(_ id: String, cornerRadius: Double, fill: Color) -> some View {
        modifier(ZoomSource(id: id, cornerRadius: cornerRadius, fill: fill))
    }

    /// Opens this screen out of its `zoomSource`. On the Mac it opens the system's usual way.
    func zoomsOpen(from id: String) -> some View {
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

    let id: String

    func body(content: Content) -> some View {
        #if os(iOS)
        if let namespace {
            content.navigationTransition(.zoom(sourceID: id, in: namespace))
        } else {
            content
        }
        #else
        content
        #endif
    }
}
