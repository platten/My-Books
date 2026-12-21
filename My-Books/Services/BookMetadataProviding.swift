import Foundation

enum MetadataError: Error, Equatable, LocalizedError {
    case notFound
    case invalidResponse
    case transport(String)

    var errorDescription: String? {
        switch self {
        case .notFound: return "No book found for that ISBN."
        case .invalidResponse: return "The book service returned an unexpected response."
        case .transport(let message): return message
        }
    }
}

protocol BookMetadataProviding: Sendable {
    func metadata(forISBN isbn: String) async throws -> BookMetadata
    /// Title/author search used by manual entry. Google Books is the
    /// primary source; implementations return at most ~10 candidates.
    func search(title: String, author: String?) async throws -> [BookMetadata]
}
