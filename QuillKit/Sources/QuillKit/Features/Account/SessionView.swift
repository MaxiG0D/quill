import SwiftUI

/// Shows the mailbox when someone is signed in and the sign-in screen when no one is.
struct SessionView: View {
    @Environment(AccountSession.self) private var session
    @Environment(\.scenePhase) private var scenePhase
    @State private var isShowingAlert = false

    private var alertTitle: Text {
        Text(verbatim: session.alert ?? "")
    }

    var body: some View {
        ZStack {
            switch session.phase {
            case .launching:
                HeroBackground()
            case .signedOut:
                SignInView()
                    .transition(.opacity)
            case .ready:
                if let store = session.store {
                    RootView()
                        .environment(store)
                        .environment(session.notifier)
                        .transition(.opacity)
                }
            }
        }
        .animation(Motion.scene, value: session.phase)
        .environment(session.pictures)
        .tint(Palette.accent)
        .task {
            await session.restore()
        }
        .alert(alertTitle, isPresented: $isShowingAlert) {
            Button("OK", action: clearAlert)
        }
        .onChange(of: session.alert) {
            isShowingAlert = session.alert != nil
        }
        .onChange(of: scenePhase) {
            if scenePhase == .background {
                BackgroundRefresh.schedule()
            }
        }
    }

    private func clearAlert() {
        session.alert = nil
    }
}

#Preview {
    SessionView()
        .environment(AccountSession())
        .environment(Router())
}
