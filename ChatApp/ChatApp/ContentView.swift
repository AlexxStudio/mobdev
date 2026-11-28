import SwiftUI
import Combine

struct ContentView: View {

    @StateObject private var auth = AuthViewModel()

    var body: some View {

        Group {

            if let session = auth.session {

                ChatListView(
                    session: session,
                    sessionState: auth.sessionState,
                    onLogout: {

                        Task {

                            await auth.logout()
                        }
                    }
                )
                .id(session.token)

            } else {

                LoginView(auth: auth)
            }
        }
        .onReceive(
            NotificationCenter.default.publisher(
                for: .sessionUnauthorized
            )
        ) { notification in

            guard let token = notification.object as? String else {
                return
            }

            auth.handleUnauthorized(token: token)
        }
    }
}

#Preview {
    ContentView()
}
