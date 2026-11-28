import Foundation
import Combine

@MainActor
final class AuthViewModel: ObservableObject {

    @Published private(set) var session: AuthSession?
    @Published private(set) var isLoading = false
    @Published var errorMessage: String?

    private(set) var sessionState = SessionState()

    private let api = APIService()
    private let keychain = KeychainService()
    private let draftStorage = DraftStorage()

    init() {
        session = keychain.loadSession()

        if session == nil {
            sessionState.invalidate()
        }
    }

    var isAuthenticated: Bool {
        session != nil
    }

    // MARK: - Вход

    func login(
        username: String,
        password: String
    ) async {

        guard !isLoading, session == nil else {
            return
        }

        let name = username.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !name.isEmpty, !password.isEmpty else {

            errorMessage = String(
                localized: "Введите логин и пароль"
            )

            return
        }

        isLoading = true
        errorMessage = nil

        defer {
            isLoading = false
        }

        do {

            let newSession = try await api.login(
                username: name,
                password: password
            )

            try Task.checkCancellation()

            try keychain.saveSession(newSession)

            sessionState = SessionState()
            session = newSession

        } catch is CancellationError {

            return

        } catch {

            errorMessage = error.localizedDescription
        }
    }

    // MARK: - Выход

    func logout() async {

        guard let currentSession = session else {
            return
        }

        clearSession()

        do {

            try await api.logout(
                token: currentSession.token
            )

        } catch {
            // Локальный выход уже выполнен.
        }
    }

    // MARK: - Истечение сессии

    func handleUnauthorized(token: String) {

        guard session?.token == token else {
            return
        }

        clearSession()

        if errorMessage == nil {

            errorMessage = String(
                localized: "Сессия истекла. Войдите снова"
            )
        }
    }

    // MARK: - Очистка данных

    private func clearSession() {

        guard let currentSession = session else {
            return
        }

        sessionState.invalidate()

        session = nil
        errorMessage = nil

        draftStorage.clearDrafts(
            username: currentSession.username
        )

        do {

            try keychain.deleteSession()

        } catch {

            errorMessage = error.localizedDescription
        }
    }
}
