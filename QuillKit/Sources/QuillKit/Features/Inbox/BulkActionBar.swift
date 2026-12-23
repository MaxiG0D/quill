import SwiftUI

/// Floating bar shown when multiple threads are selected for bulk triage.
struct BulkActionBar: View {
    @Environment(MailStore.self) private var store
    private let buttonSize = 36.0

    var body: some View {
        let ids = Array(store.selectedThreadIDs)
        let hasUnread = ids.contains { store.thread($0)?.isUnread == true }
        let hasUnstarred = ids.contains { store.thread($0)?.isStarred == false }

        HStack(spacing: 0) {
            // One line always: the number alone when the words do not fit.
            ViewThatFits(in: .horizontal) {
                Text("\(ids.count) selected")
                Text(ids.count, format: .number)
            }
            .lineLimit(1)
            .textRole(.meta)
            .fontWeight(.semibold)
            .foregroundStyle(Palette.label)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(ids.count) selected")
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, Spacing.xxs)

            IconButton(
                hasUnread ? "Mark Read" : "Mark Unread",
                systemImage: hasUnread ? "envelope.open" : "envelope.badge",
                width: buttonSize,
                height: buttonSize
            ) {
                withAnimation(Motion.quick) { store.markUnread(ids, isUnread: !hasUnread) }
            }
            .foregroundStyle(Palette.accent)
            .disabled(ids.isEmpty)

            IconButton(
                hasUnstarred ? "Star" : "Remove Star",
                systemImage: hasUnstarred ? "star" : "star.slash",
                width: buttonSize,
                height: buttonSize
            ) {
                withAnimation(Motion.quick) { store.setStarred(ids, isStarred: hasUnstarred) }
            }
            .foregroundStyle(Palette.warm)
            .disabled(ids.isEmpty)

            IconButton("Archive", systemImage: "archivebox", width: buttonSize, height: buttonSize) {
                withAnimation(Motion.list) {
                    store.archive(ids)
                    store.clearSelection()
                }
            }
            .foregroundStyle(Palette.accent)
            .disabled(ids.isEmpty)

            IconButton("Delete", systemImage: "trash", width: buttonSize, height: buttonSize) {
                withAnimation(Motion.list) { store.trash(ids) }
            }
            .foregroundStyle(Palette.destructive)
            .disabled(ids.isEmpty)

            Button("Done") {
                withAnimation(Motion.quick) { store.clearSelection() }
            }
            .textRole(.meta)
            .fontWeight(.semibold)
            .foregroundStyle(Palette.secondaryLabel)
            .buttonStyle(.plain)
            .lineLimit(1)
            .fixedSize()
            .padding(.leading, Spacing.xxs)
            .padding(.trailing, Spacing.xs)
        }
        .padding(.horizontal, Spacing.s)
        .padding(.vertical, Spacing.xxs)
        .background(Palette.surface, in: .capsule)
        .overlay {
            Capsule().strokeBorder(Palette.separator, lineWidth: 1)
        }
        .shadow(color: .black.opacity(0.12), radius: 14, y: 6)
    }
}
