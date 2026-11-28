import Foundation

struct Message: Codable, Identifiable {
    let id: Int
    let from: String
    let to: String
    let data: MessageData
    let time: Int64

    var formattedTime: String {
        let date = Date(
            timeIntervalSince1970: Double(time) / 1000
        )

        return date.formatted(
            date: .omitted,
            time: .shortened
        )
    }
}

struct MessageData: Codable {
    let text: TextContent?
    let image: ImageContent?

    enum CodingKeys: String, CodingKey {
        case text = "Text"
        case image = "Image"
    }
}

struct TextContent: Codable {
    let text: String
}

struct ImageContent: Codable {
    let link: String
}
