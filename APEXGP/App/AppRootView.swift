import SwiftUI

/// Top-level flow: authentication → onboarding → existing RootTabView.
///
/// `RootTabView` and all existing tabs are preserved exactly as they were.
struct AppRootView: View {
    @State private var session = SessionStore()

    var body: some View {
        Group {
            switch session.route {
            case .authentication:
                AuthenticationView()
                    .transition(.opacity)

            case .onboarding:
                DriverSelectionView()
                    .transition(.opacity.combined(with: .move(edge: .trailing)))

            case .application:
                RootTabView(onSignOut: {
                    session.signOut()
                })
                .transition(.opacity)
            }
        }
        .environment(session)
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.28), value: session.route)
    }
}
