import SwiftUI

/// A pushed conversation in the compact layout.
struct ThreadScreen: View {
    @Environment(MailStore.self) private var store
    @Environment(Router.self) private var router
    @Environment(\.dismiss) private var dismiss

    let threadID: MailThread.ID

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
        .onChange(of: thread == nil) { _, missing in
            if missing { dismiss() }
        }
    }

    /// The email shrinks into its row, and the row slides out of the list as soon as it lands.
    private func file(_ filing: Filing) {
        let store = store
        let id = threadID
        close()
        Task {
            try? await Task.sleep(for: .milliseconds(340))
            if SwipeCoordinator.shared.leave(id, title: filing.rawValue) { return }
            withAnimation(Motion.list) {
                switch filing {
                case .archive: store.archive(id)
                case .trash: store.trash(id)
                }
            }
        }
    }

    private func close() {
        dismiss()
    }
}
