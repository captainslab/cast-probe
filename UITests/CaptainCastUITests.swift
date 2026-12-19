import XCTest

final class CaptainCastUITests: XCTestCase {
    func testNativePhoneControls() {
        let app = XCUIApplication()
        app.launch()
        XCTAssertTrue(app.textFields["mediaURL"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["addMedia"].exists)
        XCTAssertTrue(app.buttons["Import file"].exists)
        app.tabBars.buttons["Browser"].tap()
        XCTAssertTrue(app.textFields["browserAddress"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["openYouTube"].exists)
        XCTAssertTrue(app.buttons["saveDirectVideo"].exists)
        app.tabBars.buttons["Status"].tap()
        XCTAssertTrue(app.textViews["connectionLog"].waitForExistence(timeout: 10))
    }

    func testPublicYouTubePlayback() throws {
        let app = XCUIApplication()
        app.launchArguments = ["--browser-smoke"]
        app.launch()
        let web = app.webViews.firstMatch
        XCTAssertTrue(web.waitForExistence(timeout: 20), "WebKit browser failed to appear")
        let verified = app.staticTexts["browserStatus"]
        let play = web.buttons.matching(NSPredicate(format: "label ==[c] %@ OR label ==[c] %@", "Play", "Play video")).firstMatch
        if play.waitForExistence(timeout: 30), play.isHittable { play.tap() }
        let pass = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "YouTube playback verified"), object: verified)
        XCTAssertEqual(XCTWaiter.wait(for: [pass], timeout: 35), .completed, "Public YouTube playback did not show advancing video; record as UNVERIFIED")
    }
}
