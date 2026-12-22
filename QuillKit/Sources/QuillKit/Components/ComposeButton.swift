import SwiftUI

/// The warm square button that starts a new message.
struct ComposeButton: View {
    var size = 54.0
    let action: () -> Void

    @State private var taps = 0

    var body: some View {
        Button {
            taps += 1
            action()
        } label: {
            Label("Compose", systemImage: "square.and.pencil")
                .labelStyle(.iconOnly)
                .symbolEffect(.bounce, value: taps)
                .font(.system(size: size * 0.4, weight: .medium))
                .foregroundStyle(Palette.onFill)
                .frame(width: size, height: size)
                .background(Palette.warmFill, in: .rect(cornerRadius: size * Radius.squircle, style: .continuous))
                .shadow(color: Palette.warmFill.opacity(0.3), radius: 10, y: 4)
                .contentShape(.rect(cornerRadius: size * Radius.squircle, style: .continuous))
        }
        .buttonStyle(.pressable)
        .help("New Message")
    }
}
