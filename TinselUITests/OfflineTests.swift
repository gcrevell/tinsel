import XCTest

@MainActor
final class OfflineTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testSaysWhichLightInAGroupItCantReach() {
        let app = XCUIApplication.demo(unplugging: ["demo-tree-right"])
        XCTAssert(app.staticTexts["Offline"].waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(identifier: "Offline").count, 2)
        XCTAssertFalse(app.switches["Christmas Tree"].isEnabled)
        XCTAssertFalse(app.switches["Tree Right"].isEnabled)
        XCTAssert(app.switches["Tree Left"].isEnabled)
        keepScreenshot("offline-list")
        app.staticTexts["Christmas Tree"].tap()
        XCTAssert(app.images["Offline"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.switches["Power"].isEnabled)
        XCTAssertFalse(app.sliders["Brightness"].isEnabled)
        XCTAssertFalse(app.buttons["Red"].isEnabled)
        let reason = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Tree Right: The request timed out.")).firstMatch
        XCTAssert(reason.waitForExistence(timeout: 5))
        keepScreenshot("offline-controls")
        app.swipeUp()
        XCTAssert(app.staticTexts["Tinsel lists the effects once it can reach the lights."].exists)
        keepScreenshot("offline-effects")
    }
}
