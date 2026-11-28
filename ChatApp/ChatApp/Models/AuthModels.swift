import Foundation

struct LoginRequest: Encodable {
    let name: String
    let pwd: String
}

struct AuthSession: Codable {
    let username: String
    let token: String
}
