import SwiftUI

/// The detail column of the wide layout: the open thread on a square reading surface that
/// fills the column edge to edge.
struct ThreadPane: View {
    @Environment(MailStore.self) private var store
    @Environment(Router.self) private var router

    var body: some View {
        #if os(macOS)
        VStack(spacing: 0) {
            Divider()
                .overlay(Palette.separator.opacity(0.7))
                .opacity(thread == nil ? 0 : 1)
            paneContent
                .clipped()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { ReadingSlab(tinted: thread != nil) }
        .animation(Motion.land, value: thread?.id)
        .navigationTitle("")
        .toolbar {
            SplitToolbar(thread: thread, store: store, router: router)
        }
        #else
        paneContent
            .background { ReadingSlab(tinted: thread != nil) }
            .animation(Motion.land, value: thread?.id)
            .navigationTitle("")
            #if os(iOS)
            .toolbarBackgroundVisibility(.hidden, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
            // Compose floats in the screen's bottom-right corner (see BottomRow); the thread's
            // last lines scroll clear of it.
            .contentMargins(.bottom, BottomRow.height, for: .scrollContent)
            #endif
            .toolbar {
                SplitToolbar(thread: thread, store: store, router: router)
            }
        #endif
    }

    private var paneContent: some View {
        ZStack {
            if let thread {
                ThreadDocument(thread: thread)
                    .id(thread.id)
                    .transition(.asymmetric(insertion: .offset(y: 26).combined(with: .opacity), removal: .opacity))
            } else {
                AppMark(size: 88)
                    .opacity(0.5)
                    .padding(.bottom, 32)
                    .transition(.opacity)
                    .accessibilityElement()
                    .accessibilityLabel("No conversation selected")
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var thread: MailThread? {
        store.thread(store.selectedThreadID)
    }
}

/// The reading surface: square and edge to edge, so scrolling text is never cut by a
/// curve. The list beside it is separated by the split view's divider and the tone step.
private struct ReadingSlab: View {
    var tinted: Bool

    var body: some View {
        ZStack(alignment: .top) {
            Palette.surface
            LinearGradient(
                colors: [Palette.heroTop, Palette.heroTop.opacity(0)],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: 300)
            .opacity(tinted ? 1 : 0)
        }
        .ignoresSafeArea()
    }
}
