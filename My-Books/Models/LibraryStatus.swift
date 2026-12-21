import Foundation

enum LibraryStatus: String, Codable, CaseIterable, Sendable {
    case owned
    case interested

    var displayName: String {
        switch self {
        case .owned: return "Owned"
        case .interested: return "Interested in"
        }
    }
}
