import XCTest

/// Smoke tests for the offline-first flows. They need no network, account or purchase.
final class SelahUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        XCUIApplication().launch()
    }

    private var app: XCUIApplication { XCUIApplication() }

    func testTodayShowsBrandAndTabs() {
        XCTAssertTrue(app.staticTexts["SELAH"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Save verse"].exists)
        XCTAssertTrue(app.tabBars.buttons["Saved"].exists)
        XCTAssertTrue(app.tabBars.buttons["Archive"].exists)
    }

    func testSavingAVerseShowsItInSaved() {
        app.buttons["Save verse"].tap()
        app.tabBars.buttons["Saved"].tap()
        XCTAssertTrue(app.staticTexts["Saved Verses"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Tap the heart on any verse to keep it here."].exists)
        app.tabBars.buttons["Today"].tap()
        app.buttons["Remove from saved"].tap()
    }

    func testArchiveOpens() {
        app.tabBars.buttons["Archive"].tap()
        XCTAssertTrue(app.staticTexts["Verses from days gone by"].waitForExistence(timeout: 5))
    }

    func testReadingSettingsOfferSequentialAndKJV() {
        app.tabBars.buttons["Saved"].tap()
        app.buttons["Reading settings"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["Sequential (read in Bible order)"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.descendants(matching: .any)["King James Version"].exists)
    }

    func testOptionalSignInSheetOpensAndCloses() {
        app.buttons["Sign in (optional)"].tap()
        XCTAssertTrue(app.staticTexts["Selah works fully without an account. Today’s verse, saved verses and reminders stay free, offline and on this device."].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.staticTexts["SELAH"].waitForExistence(timeout: 5))
    }

    func testShareOpensSystemShareSheet() {
        app.buttons["Share verse"].tap()
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 5)
                      || app.navigationBars["UIActivityContentView"].waitForExistence(timeout: 5)
                      || app.buttons["Copy"].waitForExistence(timeout: 5))
        sleep(6)
    }

    func testNextVerseMovesProgressButNotTheDate() {
        let date = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'TODAY'")).firstMatch.label
        let before = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'free verses this month'")).firstMatch.label
        app.buttons["Next verse"].tap()
        let after = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'free verses this month'")).firstMatch
        XCTAssertNotEqual(before, after.label)
        XCTAssertEqual(date, app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'TODAY'")).firstMatch.label)
    }
}
