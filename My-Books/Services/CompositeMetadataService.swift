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

    /// Title/author search is Google Books first (per manual-entry spec),
    /// falling back to Open Library when Google returns nothing usable.
    func search(title: String, author: String?) async throws -> [BookMetadata] {
        do {
            let results = try await fallback.search(title: title, author: author)
            if !results.isEmpty { return results }
            throw MetadataError.notFound
        } catch {
            return try await primary.search(title: title, author: author)
        }
    }
}
