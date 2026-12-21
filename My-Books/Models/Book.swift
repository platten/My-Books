import Foundation
import SwiftData

@Model
final class Book {
    var isbn: String
    var title: String
    var author: String
    var coverURL: URL?
    var status: LibraryStatus
    var source: String
    var fetchedAt: Date

    init(
        isbn: String,
        title: String,
        author: String,
        coverURL: URL? = nil,
        status: LibraryStatus,
        source: String = "Open Library",
        fetchedAt: Date = .now
    ) {
        self.isbn = isbn
        self.title = title
        self.author = author
        self.coverURL = coverURL
        self.status = status
        self.source = source
        self.fetchedAt = fetchedAt
    }
}
