import Foundation
import Combine

@MainActor
final class ChatListViewModel: ObservableObject {

    @Published var chats: [Chat] = []
    @Published var isLoading = false
    @Published var errorMessage: String?

    private let apiService = APIService()

    func loadChats(
        token: String,
        username: String,
        sessionState: SessionState
    ) async {

        guard sessionState.isActive,
              !isLoading else {
            return
        }

        isLoading = true
        errorMessage = nil

        defer {
            isLoading = false
        }

        do {

            let channelNames = try await apiService.getChannels(
                token: token
            )

            try Task.checkCancellation()

            guard sessionState.isActive else {
                return
            }

            chats = channelNames
                .map {
                    Chat(name: $0, type: .channel)
                }
                .sorted {
                    $0.name.localizedCaseInsensitiveCompare($1.name)
                        == .orderedAscending
                }

        } catch is CancellationError {

            return

        } catch {

            guard sessionState.isActive else {
                return
            }

            errorMessage = error.localizedDescription
        }
    }
}
