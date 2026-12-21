import Foundation
import XCTest
@testable import My_Books

final class StubURLProtocol: URLProtocol {
    nonisolated(unsafe) static var stubs: [String: Data] = [:]

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else { fail(); return }
        guard let data = Self.stubs[url.absoluteString] ?? Self.stubs[url.host ?? ""] else { fail(); return }
        let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: "HTTP/1.1", headerFields: [:])!
        stopLoading()
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}

    private func fail() {
        let response = HTTPURLResponse(url: request.url ?? URL(string: "https://example.invalid")!, statusCode: 404, httpVersion: "HTTP/1.1", headerFields: [:])!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }
}

final class BookMetadataServiceTests: XCTestCase {
    private func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: config)
    }

    private static let openLibraryJSON = """
    {"ISBN:9780441172719":{"title":"Dune","authors":[{"name":"Frank Herbert"}],
      "cover":{"large":"https://covers.openlibrary.org/b/id/1-L.jpg"},
      "publish_date":"1965","description":{"value":"Desert planet Arrakis."},
      "subjects":["Science fiction"]}}
    """.data(using: .utf8)!

    private static let googleBooksJSON = """
    {"items":[{"volumeInfo":{"title":"Dune","authors":["Frank Herbert"],
      "description":"Desert planet Arrakis.","publishedDate":"1965-08-01",
      "imageLinks":{"large":"https://books.google.com/large.jpg"},
      "averageRating":4.2,"ratingsCount":2100000,"categories":["Fiction"]}}]}
    """.data(using: .utf8)!

    override func tearDown() {
        StubURLProtocol.stubs.removeAll()
        super.tearDown()
    }

    func testOpenLibraryParsing() async throws {
        StubURLProtocol.stubs["openlibrary.org"] = Self.openLibraryJSON
        let metadata = try await OpenLibraryMetadataService(session: makeSession()).metadata(forISBN: "9780441172719")
        XCTAssertEqual(metadata.title, "Dune")
        XCTAssertEqual(metadata.author, "Frank Herbert")
        XCTAssertEqual(metadata.description, "Desert planet Arrakis.")
        XCTAssertEqual(metadata.subjects, ["Science fiction"])
        XCTAssertEqual(metadata.firstPublishYear, 1965)
        XCTAssertEqual(metadata.source, "Open Library")
    }

    func testGoogleBooksParsing() async throws {
        StubURLProtocol.stubs["www.googleapis.com"] = Self.googleBooksJSON
        let metadata = try await GoogleBooksMetadataService(session: makeSession()).metadata(forISBN: "9780441172719")
        XCTAssertEqual(metadata.title, "Dune")
        XCTAssertEqual(metadata.averageRating, 4.2)
        XCTAssertEqual(metadata.ratingsCount, 2_100_000)
        XCTAssertEqual(metadata.source, "Google Books")
    }

    func testCompositeFallsBackWhenPrimaryMisses() async throws {
        // No openlibrary stub -> 404 -> transport error, not notFound; so stub
        // an empty result instead to exercise the notFound fallback path.
        StubURLProtocol.stubs["openlibrary.org"] = "{}".data(using: .utf8)!
        StubURLProtocol.stubs["www.googleapis.com"] = Self.googleBooksJSON
        let service = CompositeMetadataService(
            primary: OpenLibraryMetadataService(session: makeSession()),
            fallback: GoogleBooksMetadataService(session: makeSession())
        )
        let metadata = try await service.metadata(forISBN: "9780441172719")
        XCTAssertEqual(metadata.source, "Google Books")
    }

    func testCompositeNotFoundWhenBothMiss() async {
        StubURLProtocol.stubs["openlibrary.org"] = "{}".data(using: .utf8)!
        StubURLProtocol.stubs["www.googleapis.com"] = "{\"items\":[]}".data(using: .utf8)!
        let service = CompositeMetadataService(
            primary: OpenLibraryMetadataService(session: makeSession()),
            fallback: GoogleBooksMetadataService(session: makeSession())
        )
        do {
            _ = try await service.metadata(forISBN: "9780441172719")
            XCTFail("Expected notFound")
        } catch MetadataError.notFound {
            // expected
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }
}
