import Foundation

struct GoogleBooksMetadataService: BookMetadataProviding {
    let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func metadata(forISBN isbn: String) async throws -> BookMetadata {
        var components = URLComponents(string: "https://www.googleapis.com/books/v1/volumes")!
        components.queryItems = [
            URLQueryItem(name: "q", value: "isbn:\(isbn)"),
            URLQueryItem(name: "maxResults", value: "1"),
        ]
        guard let url = components.url else { throw MetadataError.invalidResponse }
        let data: Data
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            let (responseData, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw MetadataError.transport("Google Books returned an error.")
            }
            data = responseData
        } catch let error as MetadataError {
            throw error
        } catch {
            throw MetadataError.transport(error.localizedDescription)
        }

        let root = try JSONValue.object(data)
        guard let items = root["items"] as? [[String: Any]], let first = items.first,
              let info = first["volumeInfo"] as? [String: Any],
              let metadata = Self.metadata(from: info, isbn: isbn) else {
            throw MetadataError.notFound
        }
        return metadata
    }

    func search(title: String, author: String?) async throws -> [BookMetadata] {
        var query = "intitle:\(title)"
        if let author, !author.isEmpty { query += " inauthor:\(author)" }
        var components = URLComponents(string: "https://www.googleapis.com/books/v1/volumes")!
        components.queryItems = [
            URLQueryItem(name: "q", value: query),
            URLQueryItem(name: "maxResults", value: "10"),
        ]
        guard let url = components.url else { throw MetadataError.invalidResponse }
        let data: Data
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            let (responseData, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw MetadataError.transport("Google Books returned an error.")
            }
            data = responseData
        } catch let error as MetadataError {
            throw error
        } catch {
            throw MetadataError.transport(error.localizedDescription)
        }
        let root = try JSONValue.object(data)
        guard let items = root["items"] as? [[String: Any]] else { return [] }
        return items.compactMap { item in
            guard let info = item["volumeInfo"] as? [String: Any] else { return nil }
            return Self.metadata(from: info, isbn: Self.identifier(from: info) ?? "")
        }
    }

    private static func identifier(from info: [String: Any]) -> String? {
        guard let identifiers = info["industryIdentifiers"] as? [[String: Any]] else { return nil }
        return identifiers.first(where: { $0["type"] as? String == "ISBN_13" })?["identifier"] as? String
            ?? identifiers.first?["identifier"] as? String
    }

    private static func metadata(from info: [String: Any], isbn: String) -> BookMetadata? {
        guard let title = JSONValue.string(info["title"]) else { return nil }
        let author = JSONValue.strings(info["authors"]).first ?? "Unknown author"
        let links = info["imageLinks"] as? [String: Any]
        return BookMetadata(
            isbn: isbn,
            title: title,
            author: author,
            coverURL: JSONValue.url(links?["large"])
                ?? JSONValue.url(links?["medium"])
                ?? JSONValue.url(links?["thumbnail"]),
            description: JSONValue.string(info["description"]),
            subjects: JSONValue.strings(info["categories"]),
            firstPublishYear: JSONValue.year(from: JSONValue.string(info["publishedDate"])),
            averageRating: JSONValue.double(info["averageRating"]),
            ratingsCount: JSONValue.int(info["ratingsCount"]),
            source: "Google Books"
        )
    }
}
