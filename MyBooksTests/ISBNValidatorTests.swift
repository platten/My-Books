import XCTest
@testable import My_Books

final class ISBNValidatorTests: XCTestCase {
    func testValidISBN13() {
        XCTAssertEqual(ISBNValidator.normalize("9780441172719"), "9780441172719")
    }

    func testHyphenatedISBN13() {
        XCTAssertEqual(ISBNValidator.normalize("978-0-441-17271-9"), "9780441172719")
    }

    func testISBN10ConvertsToISBN13() {
        XCTAssertEqual(ISBNValidator.normalize("0441172717"), "9780441172719")
    }

    func testBadCheckDigitIsRejected() {
        XCTAssertNil(ISBNValidator.normalize("9780441172710"))
        XCTAssertNil(ISBNValidator.normalize("0441172718"))
    }

    func testInvalidInputs() {
        XCTAssertNil(ISBNValidator.normalize(""))
        XCTAssertNil(ISBNValidator.normalize("12345"))
        XCTAssertNil(ISBNValidator.normalize("978044117271X"))
        XCTAssertNil(ISBNValidator.normalize("abcdefghijklm"))
    }
}
