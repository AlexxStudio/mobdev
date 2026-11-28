import Foundation

extension Notification.Name {
    static let sessionUnauthorized = Notification.Name(
        "sessionUnauthorized"
    )
}

final class APIService {

    private let baseURL = URL(string: "https://faerytea.name/")!
    private let session: URLSession

    init() {

        let configuration = URLSessionConfiguration.ephemeral

        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30

        session = URLSession(configuration: configuration)
    }

    // MARK: - Общий метод запроса

    private func request(
        path: String,
        method: String = "GET",
        token: String? = nil,
        body: Data? = nil,
        queryItems: [URLQueryItem] = [],
        isLogin: Bool = false
    ) async throws -> Data {

        let url = baseURL.appendingPathComponent(path)

        guard var components = URLComponents(
            url: url,
            resolvingAgainstBaseURL: false
        ) else {
            throw APIError.invalidURL
        }

        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }

        guard let finalURL = components.url else {
            throw APIError.invalidURL
        }

        var request = URLRequest(url: finalURL)

        request.httpMethod = method
        request.httpBody = body

        if let token {

            request.setValue(
                token,
                forHTTPHeaderField: "X-Auth-Token"
            )
        }

        if body != nil {

            request.setValue(
                "application/json",
                forHTTPHeaderField: "Content-Type"
            )
        }

        let data: Data
        let response: URLResponse

        do {

            (data, response) = try await session.data(for: request)

        } catch {

            if Task.isCancelled {
                throw CancellationError()
            }

            throw APIError.networkError
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }

        switch httpResponse.statusCode {

        case 200...299:

            try Task.checkCancellation()

            return data

        case 401:

            if isLogin {
                throw APIError.invalidCredentials
            }

            if let token {

                await MainActor.run {

                    NotificationCenter.default.post(
                        name: .sessionUnauthorized,
                        object: token
                    )
                }
            }

            throw APIError.unauthorized

        case 403:

            throw isLogin
                ? APIError.invalidCredentials
                : APIError.unexpectedStatus(403)

        case 500...599:

            throw APIError.serverError

        default:

            throw APIError.unexpectedStatus(
                httpResponse.statusCode
            )
        }
    }

    // MARK: - Авторизация

    func login(
        username: String,
        password: String
    ) async throws -> AuthSession {

        let loginData = LoginRequest(
            name: username,
            pwd: password
        )

        let body = try JSONEncoder().encode(loginData)

        let data = try await request(
            path: "login",
            method: "POST",
            body: body,
            isLogin: true
        )

        guard let rawToken = String(
            data: data,
            encoding: .utf8
        ) else {
            throw APIError.invalidResponse
        }

        let token = rawToken.trimmingCharacters(
            in: .whitespacesAndNewlines
        )

        guard !token.isEmpty else {
            throw APIError.invalidResponse
        }

        return AuthSession(
            username: username,
            token: token
        )
    }

    // MARK: - Выход

    func logout(token: String) async throws {

        _ = try await request(
            path: "logout",
            method: "POST",
            token: token
        )
    }

    // MARK: - Получение каналов

    func getChannels(token: String) async throws -> [String] {

        let data = try await request(
            path: "channels",
            token: token
        )

        do {

            return try JSONDecoder().decode(
                [String].self,
                from: data
            )

        } catch {

            throw APIError.decodingError
        }
    }

    // MARK: - Получение пользователей

    func getUsers(token: String) async throws -> [String] {

        let data = try await request(
            path: "users",
            token: token
        )

        do {

            return try JSONDecoder().decode(
                [String].self,
                from: data
            )

        } catch {

            throw APIError.decodingError
        }
    }

    // MARK: - Получение сообщений

    func getMessages(
        chatName: String,
        token: String,
        lastKnownId: Int? = nil,
        reverse: Bool = true
    ) async throws -> [Message] {

        var queryItems = [

            URLQueryItem(
                name: "limit",
                value: "20"
            ),

            URLQueryItem(
                name: "reverse",
                value: reverse ? "true" : "false"
            )
        ]

        if let lastKnownId {

            queryItems.append(

                URLQueryItem(
                    name: "lastKnownId",
                    value: String(lastKnownId)
                )
            )
        }

        let data = try await request(
            path: "channel/\(chatName)",
            token: token,
            queryItems: queryItems
        )

        do {

            return try JSONDecoder().decode(
                [Message].self,
                from: data
            )

        } catch {

            throw APIError.decodingError
        }
    }

    // MARK: - Отправка текстовых сообщений

    func sendTextMessage(
        chatName: String,
        text: String,
        username: String,
        token: String
    ) async throws -> Int {

        let payload = [

            "from": username,
            "to": chatName,
            "data": [
                "Text": [
                    "text": text
                ]
            ]

        ] as [String: Any]

        let body = try JSONSerialization.data(
            withJSONObject: payload
        )

        let data = try await request(
            path: "messages",
            method: "POST",
            token: token,
            body: body
        )

        guard let response = String(
            data: data,
            encoding: .utf8
        ),

        let messageID = Int(
            response.trimmingCharacters(
                in: .whitespacesAndNewlines
            )
        ) else {

            throw APIError.invalidResponse
        }

        return messageID
    }
}
