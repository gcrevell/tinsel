import XCTest

@MainActor
final class ControlTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testTurnsAGroupOffFromItsControls() {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        let power = app.switches["Power"]
        XCTAssert(waitUntil(power, is: "1"))
        XCTAssert(app.staticTexts["Glow · 80%"].waitForExistence(timeout: 5))
        keepScreenshot("tree-controls")
        power.switches.firstMatch.tap()
        XCTAssert(waitUntil(power, is: "0"))
        keepScreenshot("tree-controls-off")
        app.navigationBars.buttons.firstMatch.tap()
        XCTAssert(waitUntil(app.switches["Tree Left"], is: "0"))
        XCTAssert(waitUntil(app.switches["Window"], is: "1"))
    }

    func testShowsALightsColourAndTurnsItsStage() {
        let app = XCUIApplication.demo()
        app.staticTexts["Window"].tap()
        XCTAssert(waitUntil(app.switches["Power"], is: "1"))
        XCTAssert(app.staticTexts["Warm white · 80%"].waitForExistence(timeout: 5))
        app.descendants(matching: .any)["3D preview of every LED. Drag to turn it."].swipeLeft()
        keepScreenshot("window-controls")
    }
}
