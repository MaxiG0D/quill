import SwiftUI

/// A small tile with the file type in capitals: PDF, JPG or DOC.
struct AttachmentGlyph: View {
    let kind: AttachmentKind
    var badge: String?
    var size = 36.0

    var body: some View {
        Text(badge ?? kind.badge)
            .font(.system(size: size * 0.3, weight: .bold))
            .tracking(0.6)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .padding(.horizontal, 2)
            .foregroundStyle(Palette.onFill)
            .frame(width: size, height: size)
            .background(kind.tone.solid, in: .rect(cornerRadius: size * 0.28, style: .continuous))
            .accessibilityHidden(true)
    }
}
