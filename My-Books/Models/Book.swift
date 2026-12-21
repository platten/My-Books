import Foundation
import SwiftData

@Model
final class Book {
    // Defaults on every property are required for CloudKit-backed stores.
    var isbn: String = ""
    var title: String = ""
    var author: String = ""
    var coverURL: URL?
    var status: LibraryStatus = LibraryStatus.owned
    var source: String = "Open Library"
    var fetchedAt: Date = Date.now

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
