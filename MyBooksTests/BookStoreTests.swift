import Foundation
import SwiftData
import XCTest
@testable import My_Books

final class BookStoreTests: XCTestCase {
    private var container: ModelContainer!
    private var context: ModelContext!

    override func setUpWithError() throws {
        try super.setUpWithError()
        container = try ModelContainer(
            for: Book.self,
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        context = ModelContext(container)
    }

    override func tearDownWithError() throws {
        container = nil
        context = nil
        try super.tearDownWithError()
    }

    func testInsertFetchAndDelete() throws {
        context.insert(Book(isbn: "9780441172719", title: "Dune", author: "Frank Herbert", status: .owned))
        try context.save()

        let owned = try context.fetch(FetchDescriptor<Book>()).filter { $0.status == .owned }
        XCTAssertEqual(owned.map(\.title), ["Dune"])

        context.delete(owned[0])
        try context.save()
        XCTAssertTrue(try context.fetch(FetchDescriptor<Book>()).isEmpty)
    }

    func testDestinationInsertWhenNew() throws {
        XCTAssertEqual(
            LibraryDestination.decision(existing: [], isbn: "9780441172719", target: .owned),
            .insert
        )
    }

    func testDestinationAlreadyInTarget() throws {
        let existing = [Book(isbn: "9780441172719", title: "Dune", author: "Frank Herbert", status: .owned)]
        XCTAssertEqual(
            LibraryDestination.decision(existing: existing, isbn: "9780441172719", target: .owned),
            .alreadyInTarget
        )
    }

    func testDestinationMoveFromOtherList() throws {
        let existing = [Book(isbn: "9780441172719", title: "Dune", author: "Frank Herbert", status: .interested)]
        XCTAssertEqual(
            LibraryDestination.decision(existing: existing, isbn: "9780441172719", target: .owned),
            .move(from: .interested)
        )
    }
}
