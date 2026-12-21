import Foundation

/// Pure duplicate/move decision for adding a scanned book, kept out of the
/// view so it can be unit-tested without SwiftUI or SwiftData context.
enum LibraryDestination {
    enum Decision: Equatable {
        case insert
        case alreadyInTarget
        case move(from: LibraryStatus)
    }

    static func decision(existing: [Book], isbn: String, target: LibraryStatus) -> Decision {
        guard let match = existing.first(where: { $0.isbn == isbn }) else {
            return .insert
        }
        return match.status == target ? .alreadyInTarget : .move(from: match.status)
    }
}
