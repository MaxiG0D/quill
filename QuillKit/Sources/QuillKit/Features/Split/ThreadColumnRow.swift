import SwiftUI
#if os(macOS)
import AppKit
#endif

/// A thread in the wide layout's list column. Selected rows are filled with the accent.
struct ThreadColumnRow: View {
    @Environment(MailStore.self) private var store

    let thread: MailThread
    var query = ""
    var excerpt: String?
    /// The row's place in its section's card. Search results have none and sit on the column.
    var slot: CardSlot?
    var onFocus: () -> Void = {}

    @State private var isHovering = false

    var body: some View {
        Button(action: select) {
            MailRow(thread: thread, avatarSize: avatarSize, query: query, excerpt: excerpt, isSelected: isSelected)
                .environment(\.isOnAccent, isSelected)
                .padding(Spacing.s)
                .background(background, in: .rect(cornerRadius: Radius.medium))
        }
        .buttonStyle(.plain)
        .onHover { isHovering = $0 }
        .contextMenu {
            ThreadActions(thread: thread)
        }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .animation(Motion.quick, value: isSelected)
        .animation(Motion.quick, value: isHovering)
        #if os(macOS)
        .threadSwipeActions(thread, insets: EdgeInsets(), onAccent: isSelected)
        .opacity(isFlying ? 0 : 1)
        .pinFlightRow(thread.id, isPinned: thread.isPinned)
        .background { card }
        #else
        .threadSwipeActions(thread, insets: .columnRow, onAccent: isSelected)
        .opacity(isFlying ? 0 : 1)
        .pinFlightRow(thread.id, isPinned: thread.isPinned)
        .listRowBackground(card.padding(.horizontal, Spacing.xs))
        .listRowSeparator(.hidden)
        #endif
    }

    /// Its email is still on the way up to it.
    private var isFlying: Bool {
        thread.isPinned && PinFlight.shared.thread?.id == thread.id
    }

    private var isSelected: Bool {
        store.selectedThreadID == thread.id || store.selectedThreadIDs.contains(thread.id)
    }

    @ViewBuilder
    private var card: some View {
        if let slot {
            CardSlotBackground(slot: slot, ruleInset: Spacing.s + avatarSize.rawValue + Spacing.s)
        } else {
            Color.clear
        }
    }

    private var background: Color {
        if isSelected { return Palette.accentFill }
        return isHovering ? Palette.fill : .clear
    }

    private var avatarSize: MonogramAvatar.Size {
        #if os(macOS)
        .compact
        #else
        .medium
        #endif
    }

    private func select() {
        onFocus()
        if store.isSelecting {
            withAnimation(Motion.quick) { store.toggleSelection(thread.id) }
            return
        }
        #if os(macOS)
        let flags = NSEvent.modifierFlags
        if flags.contains(.command) {
            if store.selectedThreadIDs.isEmpty, let current = store.selectedThreadID {
                store.toggleSelection(current)
            }
            withAnimation(Motion.quick) { store.toggleSelection(thread.id) }
            return
        }
        if flags.contains(.shift) {
            withAnimation(Motion.quick) { store.selectRange(to: thread.id) }
            return
        }
        #endif
        if !store.selectedThreadIDs.isEmpty {
            store.clearSelection()
        }
        if store.hasSearchQuery {
            store.recordSearch(store.searchQuery)
        }
        store.select(thread.id)
    }
}

extension View {
    /// Strips a List row to the bare content the column draws itself.
    func plainColumnRow() -> some View {
        self
            .listRowInsets(.columnRow)
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

extension EdgeInsets {
    /// The inset around each row of the wide layout's list column.
    static let columnRow = EdgeInsets(top: 1, leading: Spacing.xs, bottom: 1, trailing: Spacing.xs)
}
