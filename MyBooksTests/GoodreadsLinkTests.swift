import XCTest
@testable import My_Books

final class GoodreadsLinkTests: XCTestCase {
    func testISBN13URL() {
        XCTAssertEqual(
            GoodreadsLink.url(forISBN: "9780441172719")?.absoluteString,
            "https://www.goodreads.com/search?q=9780441172719"
        )
    }

    func testHyphenatedISBN10Normalizes() {
        XCTAssertEqual(
            GoodreadsLink.url(forISBN: "044-1-17271-7")?.absoluteString,
            "https://www.goodreads.com/search?q=9780441172719"
        )
    }

    func testInvalidISBNReturnsNil() {
        XCTAssertNil(GoodreadsLink.url(forISBN: "9780441172710"))
        XCTAssertNil(GoodreadsLink.url(forISBN: "nope"))
    }
}
