import Foundation
import XCTest
@testable import My_Books

final class BookSearchTests: XCTestCase {
    private func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubURLProtocol.self]
        return URLSession(configuration: config)
    }

    private static let googleSearchJSON = """
    {"items":[{"volumeInfo":{"title":"Dune","authors":["Frank Herbert"],
      "publishedDate":"1965-08-01",
      "imageLinks":{"thumbnail":"https://books.google.com/thumb.jpg"},
      "averageRating":4.2,"ratingsCount":2100000,"categories":["Fiction"],
      "industryIdentifiers":[{"type":"ISBN_13","identifier":"9780441172719"}]}}]}
    """.data(using: .utf8)!

    private static let openLibrarySearchJSON = """
    {"numFound":1,"docs":[{"title":"Dune","authors":["Frank Herbert"],
      "first_publish_year":1965,"cover_i":12345,"isbn":["9780441172719"],
      "subject":["Science fiction"]}]}
    """.data(using: .utf8)!

    override func tearDown() {
        StubURLProtocol.stubs.removeAll()
        super.tearDown()
    }

    func testGoogleBooksSearchMapsResults() async throws {
        StubURLProtocol.stubs["www.googleapis.com"] = Self.googleSearchJSON
        let results = try await GoogleBooksMetadataService(session: makeSession())
            .search(title: "Dune", author: "Frank Herbert")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].title, "Dune")
        XCTAssertEqual(results[0].author, "Frank Herbert")
        XCTAssertEqual(results[0].isbn, "9780441172719")
        XCTAssertEqual(results[0].firstPublishYear, 1965)
        XCTAssertEqual(results[0].source, "Google Books")
    }

    func testGoogleBooksSearchEmptyWhenNoItems() async throws {
        StubURLProtocol.stubs["www.googleapis.com"] = "{\"totalItems\":0}".data(using: .utf8)!
        let results = try await GoogleBooksMetadataService(session: makeSession())
            .search(title: "Nope", author: nil)
        XCTAssertTrue(results.isEmpty)
    }

    func testOpenLibrarySearchMapsDocs() async throws {
        StubURLProtocol.stubs["openlibrary.org"] = Self.openLibrarySearchJSON
        let results = try await OpenLibraryMetadataService(session: makeSession())
            .search(title: "Dune", author: "Frank Herbert")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].title, "Dune")
        XCTAssertEqual(results[0].author, "Frank Herbert")
        XCTAssertEqual(results[0].isbn, "9780441172719")
        XCTAssertEqual(results[0].firstPublishYear, 1965)
        XCTAssertEqual(results[0].coverURL?.absoluteString,
                      "https://covers.openlibrary.org/b/id/12345-L.jpg")
        XCTAssertEqual(results[0].source, "Open Library")
    }

    func testCompositeSearchPrefersGoogleBooks() async throws {
        StubURLProtocol.stubs["www.googleapis.com"] = Self.googleSearchJSON
        StubURLProtocol.stubs["openlibrary.org"] = Self.openLibrarySearchJSON
        let service = CompositeMetadataService(
            primary: OpenLibraryMetadataService(session: makeSession()),
            fallback: GoogleBooksMetadataService(session: makeSession())
        )
        let results = try await service.search(title: "Dune", author: "Frank Herbert")
        XCTAssertEqual(results.first?.source, "Google Books")
    }

    func testOpenLibrarySearchEnrichesMissingISBNFromEditions() async throws {
        StubURLProtocol.stubs["openlibrary.org"] = """
        {"numFound":1,"docs":[{"key":"/works/OL24831014W","title":"Breaking Free",
          "authors":["Rachel Jeffs"],"first_publish_year":2015,"cover_i":12345}]}
        """.data(using: .utf8)!
        StubURLProtocol.stubs["https://openlibrary.org/works/OL24831014W/editions.json?limit=10"] = """
        {"size":1,"entries":[{"isbn_13":["9781509464234"],"isbn_10":["1509464239"]}]}
        """.data(using: .utf8)!
        let results = try await OpenLibraryMetadataService(session: makeSession())
            .search(title: "Breaking Free", author: "Rachel Jeffs")
        XCTAssertEqual(results.count, 1)
        XCTAssertEqual(results[0].isbn, "9781509464234")
    }

    func testCompositeSearchFallsBackWhenGoogleResultsHaveNoISBN() async throws {
        StubURLProtocol.stubs["www.googleapis.com"] = """
        {"items":[{"volumeInfo":{"title":"Breaking Free","authors":["Rachel Jeffs"],
          "publishedDate":"2015-01-01"}}]}
        """.data(using: .utf8)!
        StubURLProtocol.stubs["openlibrary.org"] = Self.openLibrarySearchJSON
        let service = CompositeMetadataService(
            primary: OpenLibraryMetadataService(session: makeSession()),
            fallback: GoogleBooksMetadataService(session: makeSession())
        )
        let results = try await service.search(title: "Breaking Free", author: "Rachel Jeffs")
        XCTAssertEqual(results.first?.source, "Open Library")
        XCTAssertEqual(results.first?.isbn, "9780441172719")
    }

    func testCompositeSearchFallsBackToOpenLibrary() async throws {
        StubURLProtocol.stubs["www.googleapis.com"] = "{\"totalItems\":0}".data(using: .utf8)!
        StubURLProtocol.stubs["openlibrary.org"] = Self.openLibrarySearchJSON
        let service = CompositeMetadataService(
            primary: OpenLibraryMetadataService(session: makeSession()),
            fallback: GoogleBooksMetadataService(session: makeSession())
        )
        let results = try await service.search(title: "Dune", author: "Frank Herbert")
        XCTAssertEqual(results.first?.source, "Open Library")
    }
}
