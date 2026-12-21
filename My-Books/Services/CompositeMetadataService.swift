import Foundation

/// Tries the primary provider first; falls back only when the book is not
/// found there. Throws `MetadataError.notFound` only if both miss.
struct CompositeMetadataService: BookMetadataProviding {
    let primary: any BookMetadataProviding
    let fallback: any BookMetadataProviding

    init(primary: any BookMetadataProviding, fallback: any BookMetadataProviding) {
        self.primary = primary
        self.fallback = fallback
    }

    func metadata(forISBN isbn: String) async throws -> BookMetadata {
        do {
            return try await primary.metadata(forISBN: isbn)
        } catch {
            // Fall back on any primary failure (not-found, quota, network) —
            // the keyless Google Books API in particular returns 429s.
            return try await fallback.metadata(forISBN: isbn)
        }
    }
}
