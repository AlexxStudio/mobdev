import Foundation

enum ChatType: String, Codable {
    case channel
    case personal
}

struct Chat: Identifiable, Codable, Hashable {
    let name: String
    let type: ChatType

    var id: String {
        "\(type.rawValue):\(name)"
    }
}
