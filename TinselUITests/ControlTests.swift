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
        showLightsList(app)
        XCTAssert(waitUntil(app.switches["Tree Left"], is: "0"))
        XCTAssert(waitUntil(app.switches["Window"], is: "1"))
    }

    func testDimsAGroupAndKeepsItsBrightnessOnceOff() {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        let brightness = app.sliders["Brightness"]
        XCTAssert(waitUntil(brightness, is: "80%"))
        brightness.adjust(toNormalizedSliderPosition: 0.3)
        XCTAssert(app.staticTexts["Glow · 80%"].waitForNonExistence(timeout: 5), "The status still says 80% after dimming.")
        let level = brightness.value as? String ?? ""
        let dimmed = app.staticTexts["Glow · \(level)"]
        XCTAssert(dimmed.exists, "The status doesn't say \(level) like the slider.")
        keepScreenshot("tree-dimmed")
        let power = app.switches["Power"].switches.firstMatch
        power.tap()
        XCTAssert(dimmed.waitForNonExistence(timeout: 5), "The tree didn't turn off.")
        XCTAssert(brightness.isEnabled)
        XCTAssertEqual(brightness.value as? String, level)
        power.tap()
        XCTAssert(dimmed.waitForExistence(timeout: 5), "The tree didn't turn back on at \(level).")
        showLightsList(app)
        let row = app.cells.containing(.switch, identifier: "Christmas Tree")
        XCTAssert(row.staticTexts["Glow · \(level)"].waitForExistence(timeout: 5), "The list doesn't show the tree at \(level).")
    }

    func testShowsAColourOnAGroupAndTurnsBackOnToIt() {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        XCTAssert(app.staticTexts["Glow · 80%"].waitForExistence(timeout: 5))
        let red = app.buttons["Red"], purple = app.buttons["Purple"]
        XCTAssertFalse(red.isSelected)
        red.tap()
        XCTAssert(app.staticTexts["Colour · 80%"].waitForExistence(timeout: 5), "The tree didn't show a colour.")
        XCTAssert(red.isSelected, "Red isn't ringed.")
        purple.tap()
        XCTAssert(purple.isSelected, "Purple isn't ringed as soon as it's tapped.")
        XCTAssertFalse(red.isSelected)
        keepScreenshot("tree-purple")
        let power = app.switches["Power"]
        power.switches.firstMatch.tap()
        XCTAssert(app.staticTexts["Colour · 80%"].waitForNonExistence(timeout: 5), "The tree didn't turn off.")
        XCTAssertFalse(purple.isSelected, "Purple is still ringed while the tree's off.")
        power.switches.firstMatch.tap()
        XCTAssert(app.staticTexts["Colour · 80%"].waitForExistence(timeout: 5), "The tree didn't turn back on to its colour.")
        XCTAssert(purple.isSelected)
        showLightsList(app)
        let row = app.cells.containing(.switch, identifier: "Christmas Tree")
        XCTAssert(row.staticTexts["Colour · 80%"].waitForExistence(timeout: 5), "The list doesn't show the tree's colour.")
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
