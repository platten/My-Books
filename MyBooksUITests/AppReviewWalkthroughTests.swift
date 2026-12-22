import XCTest

/// App-review walkthrough, driven by the DEBUG "Simulate scan" control so the
/// recording is deterministic and needs no physical barcode.
/// Flow: scan ISBN -> add to Owned -> delete -> manual add by title/author
/// -> open the book's Goodreads page.
final class AppReviewWalkthroughTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["MYBOOKS_SIMULATE_SCAN"] = "1"
        app.launch()
    }

    func testReviewWalkthrough() throws {
        capture("01-owned-empty")

        // 1. Scan the ISBN (debug simulate control feeds 9780062670533).
        let cameraButton = app.buttons["Scan a book"]
        XCTAssertTrue(cameraButton.waitForExistence(timeout: 10))
        cameraButton.tap()
        let simulate = app.buttons["Simulate scan (debug)"]
        XCTAssertTrue(simulate.waitForExistence(timeout: 10))
        simulate.tap()

        // 2. Confirm the lookup and add it to Owned.
        let addButton = app.buttons["Add to Owned"]
        XCTAssertTrue(addButton.waitForExistence(timeout: 30), "Lookup confirmation did not appear")
        capture("02-scan-confirmation")
        addButton.tap()

        let row = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "Breaking Free")
        ).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "Added book did not appear in Owned")
        capture("03-owned-with-book")

        // 3. Delete it again: swipe to reveal Delete, then confirm.
        row.swipeLeft()
        let deleteButton = app.buttons["Delete"]
        XCTAssertTrue(deleteButton.waitForExistence(timeout: 5))
        deleteButton.tap()
        let confirmDelete = app.buttons["Remove"]
        XCTAssertTrue(confirmDelete.waitForExistence(timeout: 5))
        confirmDelete.tap()
        XCTAssertTrue(row.waitForNonExistence(timeout: 5))

        // 4. Re-add manually by title and author.
        let addManually = app.buttons["Add Manually"]
        XCTAssertTrue(addManually.waitForExistence(timeout: 5))
        addManually.tap()

        let titleAuthorSegment = app.buttons["Title & author"]
        XCTAssertTrue(titleAuthorSegment.waitForExistence(timeout: 10))
        titleAuthorSegment.tap()

        let titleField = app.textFields.matching(
            NSPredicate(format: "placeholderValue == %@", "Dune")
        ).firstMatch
        XCTAssertTrue(titleField.waitForExistence(timeout: 5))
        titleField.tap()
        titleField.typeText("Breaking Free How I Escaped Polygamy, the FLDS Cult, and My Father Warren Jeffs")

        let authorField = app.textFields.matching(
            NSPredicate(format: "placeholderValue BEGINSWITH %@", "Frank Herbert")
        ).firstMatch
        XCTAssertTrue(authorField.waitForExistence(timeout: 5))
        authorField.tap()
        authorField.typeText("Rachel Jeffs")
        capture("04-manual-entry")

        let searchButton = app.buttons["Search Google Books"]
        XCTAssertTrue(searchButton.waitForExistence(timeout: 5))
        searchButton.tap()

        let result = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "Breaking Free")
        ).firstMatch
        XCTAssertTrue(result.waitForExistence(timeout: 30), "Search results did not appear")
        capture("05-search-results")
        result.tap()

        let addAgain = app.buttons["Add to Owned"]
        XCTAssertTrue(addAgain.waitForExistence(timeout: 10))
        capture("06-manual-confirmation")
        addAgain.tap()

        let reAdded = app.buttons.matching(
            NSPredicate(format: "label CONTAINS %@", "Breaking Free")
        ).firstMatch
        XCTAssertTrue(reAdded.waitForExistence(timeout: 10), "Manually added book did not appear")

        // 5. Open the book's Goodreads page from the list. Row taps can be
        // flaky against swipeable rows, so retry a few times.
        var sheetOpened = false
        for _ in 0..<3 {
            reAdded.tap()
            if app.buttons["Done"].waitForExistence(timeout: 4)
                || app.webViews.firstMatch.waitForExistence(timeout: 4) {
                sheetOpened = true
                break
            }
        }
        XCTAssertTrue(sheetOpened, "Goodreads sheet did not appear")
        Thread.sleep(forTimeInterval: 25)
        capture("07-goodreads")
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}

private extension XCUIElement {
    func waitForNonExistence(timeout: TimeInterval) -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if !exists { return true }
            RunLoop.main.run(until: Date().addingTimeInterval(0.1))
        }
        return !exists
    }
}
