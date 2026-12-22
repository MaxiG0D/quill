import SwiftUI

/// A pushed conversation in the compact layout.
struct ThreadScreen: View {
    @Environment(MailStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    let threadID: MailThread.ID
    /// Archive or Delete, run once the email has shrunk back into its row.
    @State private var filing: Filing?

    private enum Filing: String {
        case archive = "Archive", trash = "Delete"
    }

    private var thread: MailThread? {
        store.thread(threadID)
    }

    var body: some View {
        ZStack {
            HeroBackground(depth: 340)
            if let thread {
                ThreadConversation(thread: thread)
                    .toolbar {
                        ToolbarItemGroup(placement: .primaryAction) {
                            Button("Archive", systemImage: "archivebox") {
                                file(.archive)
                            }
                            .tint(Palette.accent)
                            .keyboardShortcut("e", modifiers: .command)
                            .disabled(thread.folder == .archive)
                            MoveMenu(thread: thread, onFiled: close)
                                .tint(Palette.accent)
                            Button("Delete", systemImage: "trash") {
                                file(.trash)
                            }
                            .tint(Palette.destructive)
                            .keyboardShortcut(.delete, modifiers: .command)
                            .disabled(thread.folder == .trash)
                            Menu("More", systemImage: "ellipsis") {
                                ThreadActions(thread: thread, hasMenus: false, hasTriage: false, onFiled: close)
                                LabelMenu(thread: thread)
                            }
                            .tint(Palette.accent)
                        }
                        // The system places these: along the bottom, or in the side strip on a device that has one.
                        #if os(iOS)
                        ToolbarItemGroup(placement: .bottomBar) {
                            if thread.folder == .drafts {
                                Button("Edit Draft", systemImage: "pencil") {
                                    router.draft = .editing(thread)
                                }
                                .labelStyle(.titleAndIcon)
                                .fontWeight(.semibold)
                                .buttonStyle(.borderedProminent)
                                .tint(Palette.accentFill)
                            } else {
                                ReplyActions(thread: thread)
                                    .tint(Palette.accent)
                            }
                        }
                        #endif
                    }
            }
        }
        .environment(\.closeThread, { dismiss() })
        .zoomsOpen(from: threadID)
        .navigationTitle("")
        .toolbarTitleDisplayMode(.inline)
        .task(id: threadID) {
            store.markRead(threadID)
        }
        .onDisappear(perform: finishFiling)
        .onChange(of: thread == nil) { _, missing in
            if missing { dismiss() }
        }
    }

    private func file(_ filing: Filing) {
        self.filing = filing
        close()
    }

    /// The row slides out of the list, so the two motions follow each other instead of overlapping.
    private func finishFiling() {
        guard let filing else { return }
        self.filing = nil
        if SwipeCoordinator.shared.leave(threadID, title: filing.rawValue) { return }
        withAnimation(Motion.list) {
            switch filing {
            case .archive: store.archive(threadID)
            case .trash: store.trash(threadID)
            }
        }
    }

    private func close() {
        dismiss()
    }
}
