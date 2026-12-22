import SwiftUI

/// The compact layout's conversation: the subject, then each message as a card.
struct ThreadConversation: View {
    let thread: MailThread

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var expansion: MessageExpansion
    @State private var hasArrived = false

    init(thread: MailThread) {
        self.thread = thread
        _expansion = State(initialValue: MessageExpansion(thread: thread))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.xs) {
                ThreadHeading(thread: thread)
                    .padding(.horizontal, Spacing.xxs)
                    .padding(.bottom, Spacing.xs)
                ForEach(Array(thread.messages.enumerated()), id: \.element.id) { index, message in
                    ThreadMessageCard(
                        message: message,
                        thread: thread,
                        isExpanded: expansion.contains(message)
                    ) {
                        toggle(message)
                    }
                    .arrives(index)
                }
            }
            .padding(.horizontal, Spacing.m)
            .padding(.bottom, Spacing.xl)
            .frame(maxWidth: Metrics.readingWidth)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .environment(\.hasArrived, hasArrived || reduceMotion)
        .task {
            // As the zoom lands. Opening an email keeps the app busy, and this also waits that out.
            guard !hasArrived, (try? await Task.sleep(for: .milliseconds(160))) != nil else { return }
            hasArrived = true
        }
        .onChange(of: thread.messages.count) {
            withAnimation(Motion.expand) {
                expansion.expandLatest(of: thread)
            }
        }
    }

    private func toggle(_ message: Message) {
        withAnimation(Motion.expand) {
            expansion.toggle(message)
        }
    }
}
