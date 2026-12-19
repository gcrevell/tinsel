import XCTest

@MainActor
final class MapTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testSaysWhichLightsAreMapped() {
        let app = XCUIApplication.demo()
        app.buttons["Map"].firstMatch.tap()
        XCTAssert(row(app, "Christmas Tree", saying: "Mapped in 3D").waitForExistence(timeout: 5))
        XCTAssert(row(app, "Tree Left", saying: "mapped with Christmas Tree").exists)
        XCTAssert(row(app, "Porch", saying: "Not mapped").exists)
        keepScreenshot("map")
    }

    func testShowsHowToMapAGroup() {
        let app = XCUIApplication.demo()
        app.buttons["Map"].firstMatch.tap()
        let group = row(app, "Christmas Tree", saying: "Mapped in 3D")
        XCTAssert(group.waitForExistence(timeout: 5))
        XCTAssertFalse(row(app, "Tree Left", saying: "mapped with").isEnabled)
        group.tap()
        XCTAssert(app.navigationBars["Map Christmas Tree"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Dim the room"].exists)
        keepScreenshot("map-setup")
        app.buttons["2 sides"].tap()
        XCTAssert(app.staticTexts["Map it from the front, then from its right. Enough for a tree against a wall."].waitForExistence(timeout: 2))
        app.buttons["Cancel"].tap()
        XCTAssert(app.navigationBars["Map"].waitForExistence(timeout: 5))
    }

    func testSaysWhichLightsAreOffline() {
        let app = XCUIApplication.demo(unplugging: ["demo-porch"])
        app.buttons["Map"].firstMatch.tap()
        XCTAssert(row(app, "Porch", saying: "Offline").waitForExistence(timeout: 10))
    }

    func testAsksForALightFirst() {
        let app = XCUIApplication.demo(noLights: true)
        app.buttons["Map"].firstMatch.tap()
        XCTAssert(app.staticTexts["Add a light on the Lights tab to map it."].waitForExistence(timeout: 5))
    }

    private func row(_ app: XCUIApplication, _ name: String, saying status: String) -> XCUIElement {
        app.descendants(matching: .any)
            .matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", name, status)).firstMatch
    }
}
