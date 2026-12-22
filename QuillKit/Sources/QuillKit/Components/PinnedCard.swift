import SwiftUI

/// The roomier presentation for a pinned thread: a large monogram, a two-line
/// preview, and the thread's attachment and label.
struct PinnedCard: View {
    @Environment(MailStore.self) private var store
    @Environment(Router.self) private var router: Router?
    @Environment(\.rowInk) private var ink

    let thread: MailThread

    @State private var loadingAttachmentID: Attachment.ID?

    private var upcomingEvent: MailEvent? {
        guard let latest = thread.latest,
              let event = MailEventCache.event(in: latest, subject: thread.subject),
              event.isUpcoming(at: store.now) else { return nil }
        return event
    }

    /// Where an upcoming event is, so the row can offer directions.
    private var eventAddress: MailAddress? {
        guard upcomingEvent != nil, let latest = thread.latest else { return nil }
        return MailAddressCache.address(in: latest)
    }

    private var signInCode: SignInCode? {
        guard thread.isUnread, let latest = thread.latest else { return nil }
        let body = latest.body.isEmpty ? (latest.snippet ?? "") : latest.body
        return SignInCode.find(in: "\(thread.subject)\n\(body)")
    }

    private var isInBulkSelection: Bool {
        store.isSelecting || !store.selectedThreadIDs.isEmpty
    }

    private var isChecked: Bool {
        store.selectedThreadIDs.contains(thread.id)
    }

    var body: some View {
        let resolvedLabels = store.labels(for: thread)
        let hasAccessories = !thread.attachments.isEmpty || !resolvedLabels.isEmpty || upcomingEvent != nil || signInCode != nil
        VStack(alignment: .leading, spacing: Spacing.s) {
            HStack(alignment: .top, spacing: Spacing.s) {
                if isInBulkSelection {
                    Image(systemName: isChecked ? "checkmark.circle.fill" : "circle")
                        .font(.title3)
                        .foregroundStyle(isChecked ? ink.accent : ink.secondary)
                        .padding(.top, Spacing.xs)
                }
                if let sender = thread.sender {
                    MonogramAvatar(sender, size: .large)
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack(alignment: .firstTextBaseline, spacing: Spacing.xxs + 2) {
                        if thread.isUnread {
                            UnreadMark()
                                .transition(PopTransition(turn: -180))
                        }
                        Text(thread.sender?.displayName ?? "")
                            .textRole(.sender(unread: thread.isUnread))
                            .fontWeight(thread.isUnread ? .heavy : .bold)
                            .foregroundStyle(ink.label)
                            .lineLimit(1)
                            .allowsTightening(true)
                            .minimumScaleFactor(0.85)
                            .layoutPriority(1)
                        if thread.messages.count > 1 {
                            Text("\(thread.messages.count)")
                                .textRole(.meta)
                                .foregroundStyle(ink.secondary)
                                .fixedSize()
                                .accessibilityLabel("\(thread.messages.count) messages")
                        }
                        Spacer(minLength: Spacing.xs)
                        Image(systemName: "pin.fill")
                            .font(.caption)
                            .foregroundStyle(ink.mark)
                            .accessibilityLabel("Pinned")
                            .dropsWhenPinned(thread.id)
                        ThreadStatus(thread: thread)
                            .fixedSize()
                    }
                    Text(thread.subject)
                        .font(.system(.headline, design: .serif, weight: .semibold))
                        .foregroundStyle(ink.label)
                        .lineLimit(2)
                }
            }
            Text(thread.preview)
                .font(.subheadline)
                .foregroundStyle(thread.isUnread ? ink.secondary : ink.tertiary)
                .lineLimit(2)
            if hasAccessories {
                FlowLayout(spacing: Spacing.xs) {
                    if let code = signInCode {
                        InboxCodeChip(code: code, onTint: true)
                    }
                    if let event = upcomingEvent {
                        EventChip(event: event, now: store.now, onTint: true)
                    }
                    if let address = eventAddress {
                        DirectionsChip(address: address, onTint: true)
                    }
                    if let attachment = thread.attachments.last {
                        AttachmentChip(
                            attachment: attachment,
                            extraCount: max(thread.attachments.count - 1, 0),
                            onTint: true,
                            isLoading: loadingAttachmentID == attachment.id,
                            onTap: attachment.isAvailable ? { preview(attachment) } : nil
                        )
                    }
                    ForEach(resolvedLabels) { label in
                        LabelChip(label, isPlain: true)
                    }
                }
            }
        }
        .contentShape(.rect)
        .accessibilityElement(children: .combine)
        .accessibilityValue(thread.isUnread ? "Unread" : "")
    }

    private func preview(_ attachment: Attachment) {
        guard let router else { return }
        loadingAttachmentID = attachment.id
        Task {
            defer { if loadingAttachmentID == attachment.id { loadingAttachmentID = nil } }
            do {
                router.previewAttachmentURL = try await store.previewFileURL(for: attachment)
            } catch {
                store.report(error)
            }
        }
    }
}
