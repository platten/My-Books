import Foundation

enum GoodreadsLink {
    /// Goodreads has no public API to resolve an ISBN to a book ID, so link
    /// to its ISBN search page — the right book (or edition picker) loads
    /// without any scraping. The query is the bare ISBN number, no `isbn:` prefix.
    static func url(forISBN isbn: String) -> URL? {
        guard let normalized = ISBNValidator.normalize(isbn) else { return nil }
        return URL(string: "https://www.goodreads.com/search?q=\(normalized)")
    }
}
