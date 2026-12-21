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
            data = try await Self.fetchData(from: url, using: session)
        } catch let error as MetadataError {
            throw error
        } catch {
            throw MetadataError.transport(error.localizedDescription)
        }
        let root = try JSONValue.object(data)
        guard let docs = root["docs"] as? [[String: Any]] else { return [] }
        var results = docs.compactMap { doc -> BookMetadata? in
            guard let title = JSONValue.string(doc["title"]) else { return nil }
            return BookMetadata(
                isbn: JSONValue.strings(doc["isbn"]).first ?? "",
                title: title,
        author: JSONValue.strings(doc["author_name"]).first
            ?? JSONValue.strings(doc["authors"]).first ?? "Unknown author",
                coverURL: JSONValue.int(doc["cover_i"]).flatMap {
                    URL(string: "https://covers.openlibrary.org/b/id/\($0)-L.jpg")
                },
                subjects: JSONValue.strings(doc["subject"]),
                firstPublishYear: JSONValue.int(doc["first_publish_year"]),
                source: "Open Library"
            )
        }
        // search.json rarely includes ISBNs; enrich results that lack one
        // from the work's editions so duplicate/Goodreads links keep working.
        await withTaskGroup(of: (Int, String?).self) { group in
            for (index, result) in results.enumerated() where result.isbn.isEmpty {
                guard let key = docs[index]["key"] as? String, key.hasPrefix("/works/") else { continue }
                group.addTask {
                    (index, await self.isbnForWork(key))
                }
            }
            for await (index, isbn) in group {
                guard let isbn, !isbn.isEmpty else { continue }
                var result = results[index]
                result.isbn = isbn
                results[index] = result
            }
        }
        return results
    }

    private func isbnForWork(_ key: String) async -> String? {
        guard let url = URL(string: "https://openlibrary.org\(key)/editions.json?limit=10") else { return nil }
        guard let data = try? await Self.fetchData(from: url, using: session),
              let root = try? JSONValue.object(data),
              let editions = (root["entries"] as? [[String: Any]]) ?? (root["docs"] as? [[String: Any]]) else { return nil }
        for edition in editions {
            for field in ["isbn_13", "isbn_10"] {
                if let candidate = JSONValue.strings(edition[field]).first,
                   let normalized = ISBNValidator.normalize(candidate) {
                    return normalized
                }
            }
        }
        return nil
    }

    /// Fetches with retries on transport errors and 429/5xx responses —
    /// Open Library rate-limits anonymous clients aggressively.
    private static func fetchData(from url: URL, using session: URLSession) async throws -> Data {
        var lastError: Error = MetadataError.transport("Open Library returned an error.")
        for attempt in 0..<5 {
            var request = URLRequest(url: url)
            request.timeoutInterval = 20
            do {
                let (data, response) = try await session.data(for: request)
                if let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) {
                    return data
                }
                lastError = MetadataError.transport("Open Library returned an error.")
            } catch {
                lastError = error
            }
            if attempt < 4 {
                try? await Task.sleep(for: .seconds(2.5))
            }
        }
        throw lastError
    }
}
