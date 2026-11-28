import Foundation

@MainActor
final class SessionState {

    private(set) var isActive = true

    func invalidate() {
        isActive = false
    }
}
