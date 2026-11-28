import Foundation

final class DraftStorage {

    private let defaults = UserDefaults.standard

    private func key(for username: String) -> String {
        "drafts.\(username)"
    }

    // MARK: - Получение всех черновиков

    func loadDrafts(username: String) -> [String: String] {
        defaults.dictionary(
            forKey: key(for: username)
        ) as? [String: String] ?? [:]
    }

    // MARK: - Получение черновика чата

    func loadDraft(
        username: String,
        channel: String
    ) -> String {
        loadDrafts(username: username)[channel] ?? ""
    }

    // MARK: - Сохранение черновика

    func saveDraft(
        _ text: String,
        username: String,
        channel: String
    ) {
        var drafts = loadDrafts(username: username)

        if text.isEmpty {
            drafts.removeValue(forKey: channel)
        } else {
            drafts[channel] = text
        }

        defaults.set(
            drafts,
            forKey: key(for: username)
        )
    }

    // MARK: - Удаление черновика чата

    func removeDraft(
        username: String,
        channel: String
    ) {
        saveDraft(
            "",
            username: username,
            channel: channel
        )
    }

    // MARK: - Удаление черновиков пользователя

    func clearDrafts(username: String) {
        defaults.removeObject(
            forKey: key(for: username)
        )
    }
}
