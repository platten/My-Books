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
              let title = JSONValue.string(info["title"]) else {
            throw MetadataError.notFound
        }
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
