import XCTest

@MainActor
final class LightsListTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testShowsEachLightAndWhatItsPlaying() {
        let app = XCUIApplication.demo()
        XCTAssert(app.staticTexts["2 lights · 800 LEDs"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Warm white · 80%"].waitForExistence(timeout: 5))
        keepScreenshot("lights")
    }

    func testTurnsAGroupOffAndBackOn() {
        let app = XCUIApplication.demo()
        let tree = app.switches["Christmas Tree"]
        XCTAssert(waitUntil(tree, is: "1"))
        tree.tap()
        XCTAssert(waitUntil(tree, is: "0"))
        XCTAssert(waitUntil(app.switches["Tree Left"], is: "0"))
        XCTAssert(waitUntil(app.switches["Tree Right"], is: "0"))
        XCTAssert(waitUntil(app.switches["Window"], is: "1"))
        keepScreenshot("tree-off")
        tree.tap()
        XCTAssert(waitUntil(app.switches["Tree Left"], is: "1"))
        XCTAssertEqual(app.staticTexts.matching(identifier: "Glow · 80%").count, 3)
    }

    func testEmptyPageHasNothingToScroll() {
        let app = XCUIApplication.demo(noLights: true)
        XCTAssert(app.staticTexts["No Lights Yet"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.collectionViews.firstMatch.exists)
        XCTAssertFalse(app.scrollViews.firstMatch.exists)
        keepScreenshot("no-lights")
    }
}
