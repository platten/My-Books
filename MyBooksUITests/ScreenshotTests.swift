import XCTest

/// Captures one full-resolution screenshot per screen for App Store
/// Connect (iPhone 17, medium display). Driven by the DEBUG
/// "Simulate scan" control so the run is deterministic.
/// Screenshots are exported from the .xcresult with xcresulttool.
final class ScreenshotTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchEnvironment["MYBOOKS_SIMULATE_SCAN"] = "1"
        app.launch()
    }

    func testCaptureAllScreens() throws {
        // Owned — empty state.
        capture("01-owned-empty")

        // Scanner full screen, then add confirmation for Owned.
        scan()
        capture("02-scanner")
        simulateAndConfirm(addButton: "Add to Owned", capture: "03-owned-confirmation")
        capture("04-owned-with-book")

        // Interested in — empty, confirmation, populated.
        selectTab("Interested in")
        capture("05-interested-empty")
        scan()
        simulateAndConfirm(addButton: "Add to Interested in", capture: "06-interested-confirmation")
        capture("07-interested-with-book")

        // Research — empty state only; the detail capture runs in its own
        // fresh-launch test because the scanner misbehaves after prior scans.
        selectTab("Research")
        capture("08-research-empty")
    }

    /// Scanner screen without the simulation flag, so the capture is
    /// free of debug-only UI.
    func testCaptureScannerOnly() throws {
        app.launchEnvironment.removeValue(forKey: "MYBOOKS_SIMULATE_SCAN")
        // Re-launch without the flag: setUp already launched with it.
        app.terminate()
        app.launch()
        let camera = app.buttons["Scan a book"]
        XCTAssertTrue(camera.waitForExistence(timeout: 10))
        camera.tap()
        Thread.sleep(forTimeInterval: 2)
        XCTAssertFalse(app.buttons["Simulate scan (debug)"].exists)
        capture("02-scanner")
    }

    func testCaptureResearchDetail() throws {
        selectTab("Research")
        // Wait for the Research navigation title so the tab switch has
        // settled before opening the scanner (the cover reads the
        // selected tab at presentation time).
        XCTAssertTrue(app.staticTexts["Research"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 1)
        capture("08-research-empty")
        scan()
        // Diagnostic: the scanner subtitle shows which tab it thinks
        // it's serving ("Researching this book" vs "Adding to Owned").
        capture("08b-scanner-subtitle")
        // Cancel and re-open: if the first presentation raced, the
        // second one should show the Research subtitle.
        app.buttons["Cancel"].tap()
        Thread.sleep(forTimeInterval: 1)
        scan()
        capture("08c-scanner-subtitle-2")
        let simulate = app.buttons["Simulate scan (debug)"]
        XCTAssertTrue(simulate.waitForExistence(timeout: 10))
        simulate.tap()
        // The lookup takes a few seconds; wait for either destination
        // before deciding the scanner opened the wrong one.
        let wrongDestination = app.buttons["Add to Owned"]
        let rightDestination = app.buttons["Goodreads"]
        if wrongDestination.waitForExistence(timeout: 20) && !rightDestination.exists {
            app.buttons["Cancel"].tap()
            Thread.sleep(forTimeInterval: 1)
            scan()
            XCTAssertTrue(simulate.waitForExistence(timeout: 10))
            simulate.tap()
            XCTAssertTrue(rightDestination.waitForExistence(timeout: 20),
                        "Research detail did not load after retry")
        }
        let title = app.staticTexts.matching(
            NSPredicate(format: "label CONTAINS %@", "Breaking Free")
        ).firstMatch
        if !title.waitForExistence(timeout: 30) {
            // Lookup can flake on network; retry once.
            let retry = app.buttons["Retry"]
            if retry.waitForExistence(timeout: 5) { retry.tap() }
            XCTAssertTrue(title.waitForExistence(timeout: 30), "Research detail did not load")
        }
        Thread.sleep(forTimeInterval: 2)
        capture("09-research-detail")

        // Goodreads sheet from the research detail's toolbar button
        // (the in-content button sits below the scroll fold).
        let goodreads = app.buttons["Goodreads"]
        XCTAssertTrue(goodreads.waitForExistence(timeout: 10))
        goodreads.tap()
        let sheetOpened = app.buttons["Done"].waitForExistence(timeout: 5)
            || app.webViews.firstMatch.waitForExistence(timeout: 5)
        XCTAssertTrue(sheetOpened, "Goodreads sheet did not appear")
        Thread.sleep(forTimeInterval: 10)
        capture("10-goodreads")
    }

    private func scan() {
        // The glass camera button can swallow a tap right after a tab
        // switch, so retry until the scanner's debug control appears.
        for _ in 0..<3 {
            let camera = app.buttons["Scan a book"]
            XCTAssertTrue(camera.waitForExistence(timeout: 10))
            camera.tap()
            if app.buttons["Simulate scan (debug)"].waitForExistence(timeout: 5) {
                return
            }
        }
        XCTFail("Scanner did not open")
    }

    private func simulateAndConfirm(addButton: String, capture name: String) {
        let simulate = app.buttons["Simulate scan (debug)"]
        XCTAssertTrue(simulate.waitForExistence(timeout: 10))
        simulate.tap()
        let add = app.buttons[addButton]
        XCTAssertTrue(add.waitForExistence(timeout: 30), "Confirmation did not appear for \(addButton)")
        capture(name)
        add.tap()
    }

    private func selectTab(_ title: String) {
        let tab = app.buttons[title]
        XCTAssertTrue(tab.waitForExistence(timeout: 10), "Tab \(title) not found")
        tab.tap()
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
