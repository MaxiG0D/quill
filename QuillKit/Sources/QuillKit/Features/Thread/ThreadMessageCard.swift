import SwiftUI

/// One message in a conversation. Collapsed it is a single line, expanded it shows everything.
struct ThreadMessageCard: View {
    let message: Message
    let thread: MailThread
    let isExpanded: Bool
    let toggle: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.m) {
            MessageHeader(
                message: message,
                thread: thread,
                isExpanded: isExpanded,
                isStarred: thread.isStarred,
                onToggle: toggle
            )

            if isExpanded {
                MessageBody(message: message, subject: thread.subject)
                    .transition(.opacity)
            }
        }
        .padding(isExpanded ? Spacing.l : Spacing.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background {
            RoundedRectangle(cornerRadius: Radius.large, style: .continuous)
                .fill(Palette.surface)
                .shadow(color: .black.opacity(0.06), radius: 12, y: 4)
        }
    }
}
