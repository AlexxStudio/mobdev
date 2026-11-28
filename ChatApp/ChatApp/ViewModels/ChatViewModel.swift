import Foundation
import Combine

enum DeliveryStatus {
    case sending
    case sent
    case failed
}

struct OutgoingMessage: Identifiable {
    let id = UUID()
    let text: String
    var status: DeliveryStatus = .sending
    var serverID: Int?
}

@MainActor
final class ChatViewModel: ObservableObject {

    @Published var messages: [Message] = []
    @Published var outgoingMessages: [OutgoingMessage] = []

    @Published var messageText = "" {
        didSet {
            saveCurrentDraft()
        }
    }

    @Published var isLoading = false
    @Published var isSending = false
    @Published var isLoadingOlder = false
    @Published var hasMoreMessages = true
    @Published var errorMessage: String?

    private let api = APIService()
    private let draftStorage = DraftStorage()

    private var draftUsername: String?
    private var draftChannel: String?
    private var sessionState: SessionState?

    private var isSessionActive: Bool {
        sessionState?.isActive == true
    }

    // MARK: - Черновики

    func restoreDraft(
        username: String,
        chatName: String,
        sessionState: SessionState
    ) {

        guard sessionState.isActive else {
            return
        }

        guard draftUsername != username ||
              draftChannel != chatName ||
              self.sessionState !== sessionState else {
            return
        }

        self.sessionState = sessionState

        draftUsername = username
        draftChannel = chatName

        messageText = draftStorage.loadDraft(
            username: username,
            channel: chatName
        )
    }

    private func saveCurrentDraft() {

        guard isSessionActive,
              let username = draftUsername,
              let channel = draftChannel else {
            return
        }

        draftStorage.saveDraft(
            messageText,
            username: username,
            channel: channel
        )
    }

    // MARK: - Загрузка сообщений

    func loadMessages(
        chatName: String,
        token: String
    ) async {

        guard isSessionActive,
              !isLoading,
              !isLoadingOlder else {
            return
        }

        isLoading = true
        errorMessage = nil

        defer {
            isLoading = false
        }

        do {

            if messages.isEmpty {

                let page = try await api.getMessages(
                    chatName: chatName,
                    token: token
                )

                try Task.checkCancellation()

                guard isSessionActive else {
                    return
                }

                mergeMessages(page)
                hasMoreMessages = page.count == 20

            } else {

                var cursor = messages.last!.id

                while true {

                    guard isSessionActive else {
                        return
                    }

                    let page = try await api.getMessages(
                        chatName: chatName,
                        token: token,
                        lastKnownId: cursor,
                        reverse: false
                    )

                    try Task.checkCancellation()

                    guard isSessionActive else {
                        return
                    }

                    mergeMessages(page)

                    guard page.count == 20,
                          let nextID = page.map(\.id).max(),
                          nextID > cursor else {
                        break
                    }

                    cursor = nextID
                }
            }

        } catch is CancellationError {

            return

        } catch {

            guard isSessionActive else {
                return
            }

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Предыдущие сообщения

    func loadOlderMessages(
        chatName: String,
        token: String
    ) async {

        guard isSessionActive,
              !isLoading,
              !isLoadingOlder,
              hasMoreMessages,
              let oldestID = messages.first?.id else {
            return
        }

        isLoadingOlder = true
        errorMessage = nil

        defer {
            isLoadingOlder = false
        }

        do {

            let page = try await api.getMessages(
                chatName: chatName,
                token: token,
                lastKnownId: oldestID
            )

            try Task.checkCancellation()

            guard isSessionActive else {
                return
            }

            let olderMessages = page.filter {
                $0.id < oldestID
            }

            mergeMessages(olderMessages)

            hasMoreMessages =
                page.count == 20 && !olderMessages.isEmpty

        } catch is CancellationError {

            return

        } catch {

            guard isSessionActive else {
                return
            }

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Объединение без дубликатов

    private func mergeMessages(_ newMessages: [Message]) {

        guard isSessionActive else {
            return
        }

        var uniqueMessages: [Int: Message] = [:]

        for message in messages {
            uniqueMessages[message.id] = message
        }

        for message in newMessages {
            uniqueMessages[message.id] = message
        }

        messages = uniqueMessages.values.sorted {
            $0.id < $1.id
        }

        outgoingMessages.removeAll { outgoing in

            guard let serverID = outgoing.serverID else {
                return false
            }

            return uniqueMessages[serverID] != nil
        }
    }

    // MARK: - Отправка нового сообщения

    func sendMessage(
        chatName: String,
        username: String,
        token: String
    ) async {

        let originalText = messageText

        let text = originalText.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard isSessionActive,
              !text.isEmpty,
              !isSending else {
            return
        }

        let outgoing = OutgoingMessage(text: text)

        outgoingMessages.append(outgoing)

        await performSend(
            id: outgoing.id,
            originalText: originalText,
            chatName: chatName,
            username: username,
            token: token
        )
    }

    // MARK: - Повторная отправка

    func retryMessage(
        id: UUID,
        chatName: String,
        username: String,
        token: String
    ) async {

        guard isSessionActive,
              !isSending,
              let message = outgoingMessages.first(
                where: { $0.id == id }
              ),
              message.status == .failed else {
            return
        }

        await performSend(
            id: id,
            originalText: message.text,
            chatName: chatName,
            username: username,
            token: token
        )
    }

    // MARK: - Возврат текста в редактор

    func restoreFailedMessage(id: UUID) {

        guard isSessionActive,
              let index = outgoingMessages.firstIndex(
                where: { $0.id == id && $0.status == .failed }
              ) else {
            return
        }

        let text = outgoingMessages[index].text

        if messageText.isEmpty {

            messageText = text

        } else if messageText != text {

            messageText += "\n" + text
        }

        outgoingMessages.remove(at: index)
    }

    // MARK: - Выполнение отправки

    private func performSend(
        id: UUID,
        originalText: String,
        chatName: String,
        username: String,
        token: String
    ) async {

        guard isSessionActive,
              !isSending,
              let index = outgoingMessages.firstIndex(
                where: { $0.id == id }
              ) else {
            return
        }

        let text = outgoingMessages[index].text

        outgoingMessages[index].status = .sending

        isSending = true
        errorMessage = nil

        defer {
            isSending = false
        }

        do {

            let serverID = try await api.sendTextMessage(
                chatName: chatName,
                text: text,
                username: username,
                token: token
            )

            guard isSessionActive else {
                return
            }

            if let currentIndex = outgoingMessages.firstIndex(
                where: { $0.id == id }
            ) {

                outgoingMessages[currentIndex].status = .sent
                outgoingMessages[currentIndex].serverID = serverID
            }

            if messageText == originalText {
                messageText = ""
            }

            mergeMessages([])

            await loadMessages(
                chatName: chatName,
                token: token
            )

        } catch {

            guard isSessionActive else {
                return
            }

            if let currentIndex = outgoingMessages.firstIndex(
                where: { $0.id == id }
            ) {

                outgoingMessages[currentIndex].status = .failed
            }

            errorMessage = nil
        }
    }
}
