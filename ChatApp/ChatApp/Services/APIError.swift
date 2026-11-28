import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case invalidCredentials
    case unauthorized
    case networkError
    case serverError
    case decodingError
    case unexpectedStatus(Int)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return String(localized: "Некорректный адрес сервера")
        case .invalidResponse:
            return String(localized: "Некорректный ответ сервера")
        case .invalidCredentials:
            return String(localized: "Неверный логин или пароль")
        case .unauthorized:
            return String(localized: "Сессия истекла. Войдите снова")
        case .networkError:
            return String(localized: "Не удалось связаться с сервером")
        case .serverError:
            return String(localized: "Сервис временно недоступен")
        case .decodingError:
            return String(localized: "Не удалось обработать данные")
        case .unexpectedStatus(let code):
            return String(localized: "Ошибка запроса: \(code)")
        }
    }
}
