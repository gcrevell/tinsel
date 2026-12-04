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

    func testShowsALightAndTurnsItsStageWithSidewaysDragsOnly() {
        let app = XCUIApplication.demo()
        app.staticTexts["Window"].tap()
        XCTAssert(waitUntil(app.switches["Power"], is: "1"))
        XCTAssert(app.staticTexts["Warm white · 80%"].waitForExistence(timeout: 5))
        let stage = app.descendants(matching: .any)["3D preview of every LED. Drag sideways to turn it."]
        let facing = stage.screenshot().pngRepresentation
        stage.swipeUp()
        XCTAssert(waitUntil(stage, looksLike: facing), "A drag that starts upwards turned the stage.")
        stage.swipeLeft()
        XCTAssertNotEqual(stage.screenshot().pngRepresentation, facing, "A sideways drag didn't turn the stage.")
        keepScreenshot("window-controls")
    }

    private func waitUntil(_ element: XCUIElement, looksLike png: Data) -> Bool {
        let looksTheSame = NSPredicate { _, _ in
            MainActor.assumeIsolated { element.screenshot().pngRepresentation == png }
        }
        return XCTWaiter().wait(for: [XCTNSPredicateExpectation(predicate: looksTheSame, object: nil)], timeout: 5) == .completed
    }
}
