import XCTest

@MainActor
final class StudioTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testPreviewsTheChosenEffectOnTheFirstGroup() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        let target = app.buttons["Play On"]
        XCTAssert(target.waitForExistence(timeout: 5))
        XCTAssertEqual(target.value as? String, "Christmas Tree")
        XCTAssert(app.otherElements["3D preview of every LED. Drag sideways to turn it."].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["Rainbow"].isSelected)
        app.buttons["Spiral"].tap()
        XCTAssert(app.buttons["Spiral"].isSelected)
        XCTAssertFalse(app.buttons["Rainbow"].isSelected)
        keepScreenshot("studio")
    }

    func testKeepsTheEffectOnAnotherLight() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        app.buttons["Spiral"].tap()
        let target = app.buttons["Play On"]
        target.tap()
        app.buttons["Porch"].tap()
        XCTAssertEqual(target.value as? String, "Porch")
        XCTAssert(app.buttons["Spiral"].isSelected)
        XCTAssert(app.otherElements["3D preview of every LED. Drag sideways to turn it."].waitForExistence(timeout: 5))
    }

    func testAsksForALightFirst() {
        let app = XCUIApplication.demo(noLights: true)
        app.buttons["Studio"].firstMatch.tap()
        XCTAssert(app.staticTexts["Add a light on the Lights tab to design a pattern for it."].waitForExistence(timeout: 5))
    }
}
