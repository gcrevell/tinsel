import XCTest

@MainActor
final class StudioTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testPreviewsTheChosenEffectOnTheFirstGroup() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        XCTAssert(app.otherElements["3D preview of every LED. Drag sideways to turn it."].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["Rainbow"].isSelected)
        app.buttons["Spiral"].tap()
        XCTAssert(app.buttons["Spiral"].isSelected)
        XCTAssertFalse(app.buttons["Rainbow"].isSelected)
        keepScreenshot("studio")
    }

    func testAsksForALightFirst() {
        let app = XCUIApplication.demo(noLights: true)
        app.buttons["Studio"].firstMatch.tap()
        XCTAssert(app.staticTexts["Add a light on the Lights tab to design a pattern for it."].waitForExistence(timeout: 5))
    }
}
