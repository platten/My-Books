import Foundation

struct OpenLibraryMetadataService: BookMetadataProviding {
    let session: URLSession

    init(session: URLSession = .shared) {
        self.session = session
    }

    func metadata(forISBN isbn: String) async throws -> BookMetadata {
        guard let url = URL(string: "https://openlibrary.org/api/books?bibkeys=ISBN:\(isbn)&jscmd=data&format=json") else {
            throw MetadataError.invalidResponse
        }
        let data: Data
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            let (responseData, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw MetadataError.transport("Open Library returned an error.")
            }
            data = responseData
        } catch let error as MetadataError {
            throw error
        } catch {
            throw MetadataError.transport(error.localizedDescription)
        }

        let root = try JSONValue.object(data)
        guard let entry = root["ISBN:\(isbn)"] as? [String: Any] else {
            throw MetadataError.notFound
        }
        guard let title = JSONValue.string(entry["title"]) else {
            throw MetadataError.invalidResponse
        }
        let author = ((entry["authors"] as? [[String: Any]] ?? [])
            .compactMap { JSONValue.string($0["name"]) }.first ?? "Unknown author")
        let cover = entry["cover"] as? [String: Any]
        let year = JSONValue.year(from: JSONValue.string(entry["publish_date"]))
            ?? JSONValue.int(entry["first_publish_date"])
        return BookMetadata(
            isbn: isbn,
            title: title,
            author: author,
            coverURL: JSONValue.url(cover?["large"]) ?? JSONValue.url(cover?["medium"]),
            description: JSONValue.string(entry["description"]),
            subjects: JSONValue.strings(entry["subjects"]),
            firstPublishYear: year,
            source: "Open Library"
        )
    }

    func search(title: String, author: String?) async throws -> [BookMetadata] {
        var components = URLComponents(string: "https://openlibrary.org/search.json")!
        var items = [
            URLQueryItem(name: "title", value: title),
            URLQueryItem(name: "limit", value: "10"),
        ]
        if let author, !author.isEmpty {
            items.append(URLQueryItem(name: "author", value: author))
        }
        components.queryItems = items
        guard let url = components.url else { throw MetadataError.invalidResponse }
        let data: Data
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            let (responseData, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw MetadataError.transport("Open Library returned an error.")
            }
            data = responseData
        } catch let error as MetadataError {
            throw error
        } catch {
            throw MetadataError.transport(error.localizedDescription)
        }
        let root = try JSONValue.object(data)
        guard let docs = root["docs"] as? [[String: Any]] else { return [] }
        return docs.compactMap { doc in
            guard let title = JSONValue.string(doc["title"]) else { return nil }
            let isbn = JSONValue.strings(doc["isbn"]).first ?? ""
            return BookMetadata(
                isbn: isbn,
                title: title,
                author: JSONValue.strings(doc["authors"]).first ?? "Unknown author",
                coverURL: JSONValue.int(doc["cover_i"]).flatMap {
                    URL(string: "https://covers.openlibrary.org/b/id/\($0)-L.jpg")
                },
                subjects: JSONValue.strings(doc["subject"]),
                firstPublishYear: JSONValue.int(doc["first_publish_year"]),
                source: "Open Library"
            )
        }
    }
}
