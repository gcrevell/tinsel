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
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Scan the tree from the front")).firstMatch.exists)
        app.buttons["Cancel"].tap()
        XCTAssert(app.navigationBars["Map"].waitForExistence(timeout: 5))
    }

    func testMapsALightFromTwoScans() {
        let app = XCUIApplication.demo()
        app.buttons["Map"].firstMatch.tap()
        let porch = row(app, "Porch", saying: "Not mapped")
        XCTAssert(porch.waitForExistence(timeout: 5))
        porch.tap()
        app.buttons["Open Camera"].tap()
        XCTAssert(app.staticTexts["Scan 1"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["From the front"].exists)
        XCTAssertFalse(app.buttons["Done"].exists)
        XCTAssert(app.staticTexts["Stand back so the whole tree is in the picture."].exists)
        keepScreenshot("map-capture-ready")
        app.buttons["Start Scan 1"].tap()
        let halfway = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "([5-9][0-9]|1[0-9]{2}) of 200 LEDs found"))
        XCTAssert(halfway.firstMatch.waitForExistence(timeout: 30))
        let status = NSPredicate(format: "label MATCHES %@", "Lighting LED [0-9]+ on Porch · about [0-9]+ sec left on this scan")
        XCTAssert(app.staticTexts.matching(status).firstMatch.exists)
        keepScreenshot("map-capture")
        XCTAssert(app.buttons["Start Scan 2"].waitForExistence(timeout: 30))
        XCTAssert(app.staticTexts["200 of 200 LEDs found"].exists)
        XCTAssert(app.staticTexts["From the right"].exists)
        XCTAssertFalse(app.buttons["Done"].exists)
        keepScreenshot("map-capture-turn")
        app.buttons["Start Scan 2"].tap()
        XCTAssert(app.buttons["Done"].waitForExistence(timeout: 30))
        keepScreenshot("map-capture-done")
        app.buttons["Done"].tap()
        XCTAssert(app.navigationBars["Review Map"].waitForExistence(timeout: 10))
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]+ of 200 LEDs seen")).firstMatch.exists)
        XCTAssert(app.staticTexts["Scan 2"].exists)
        XCTAssert(app.staticTexts["From the right"].exists)
        keepScreenshot("map-review")
        app.buttons["Options for Scan 1"].tap()
        XCTAssert(app.buttons["Retake Scan 1"].waitForExistence(timeout: 2))
        XCTAssertFalse(app.buttons["Remove Scan 1"].isEnabled)
        keepScreenshot("map-retake-menu")
        app.buttons["Retake Scan 1"].tap()
        XCTAssert(app.staticTexts["Go back to where you stood for scan 1."].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Scan 1"].exists)
        XCTAssert(app.staticTexts["From the front"].exists)
        keepScreenshot("map-retake")
        app.buttons["Start Scan 1"].tap()
        XCTAssert(app.buttons["Done"].waitForExistence(timeout: 30))
        app.buttons["Done"].tap()
        XCTAssert(app.navigationBars["Review Map"].waitForExistence(timeout: 10))
        app.buttons["Add Scan"].tap()
        XCTAssert(app.staticTexts["Scan 3"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["From the back"].exists)
        app.buttons["Start Scan 3"].tap()
        XCTAssert(app.buttons["Done"].waitForExistence(timeout: 30))
        app.buttons["Done"].tap()
        XCTAssert(app.navigationBars["Review Map"].waitForExistence(timeout: 10))
        XCTAssert(app.staticTexts["Scan 3"].exists)
        keepScreenshot("map-review-scans")
        app.buttons["Options for Scan 3"].tap()
        app.buttons["Remove Scan 3"].tap()
        XCTAssert(app.staticTexts["Scan 3"].waitForNonExistence(timeout: 5))
        XCTAssert(app.staticTexts["Porch keeps its old layout too, so you can restore it from Map if this one looks wrong."].exists)
        app.buttons["Save to Lights"].tap()
        XCTAssert(app.navigationBars["Map"].waitForExistence(timeout: 5))
        let mapped = row(app, "Porch", saying: "Mapped in 3D")
        XCTAssert(mapped.waitForExistence(timeout: 5))
        keepScreenshot("map-saved")
        mapped.tap()
        XCTAssert(app.navigationBars["Map Porch"].waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssert(app.buttons["Restore Old Layout"].waitForExistence(timeout: 2))
        keepScreenshot("map-restore")
        app.buttons["Restore Old Layout"].tap()
        XCTAssert(app.navigationBars["Map"].waitForExistence(timeout: 5))
        XCTAssert(row(app, "Porch", saying: "Not mapped").waitForExistence(timeout: 5))
    }

    func testCancelsMapping() {
        let app = XCUIApplication.demo()
        app.buttons["Map"].firstMatch.tap()
        let tree = row(app, "Christmas Tree", saying: "Mapped in 3D")
        XCTAssert(tree.waitForExistence(timeout: 5))
        tree.tap()
        app.buttons["Open Camera"].tap()
        XCTAssert(app.buttons["Start Scan 1"].waitForExistence(timeout: 5))
        app.buttons["Start Scan 1"].tap()
        XCTAssert(app.staticTexts["Scan 1"].exists)
        let found = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[2-9][0-9]{2} of 800 LEDs found"))
        XCTAssert(found.firstMatch.waitForExistence(timeout: 60))
        keepScreenshot("map-capture-tree")
        app.buttons["Pause"].tap()
        XCTAssert(app.buttons["Resume"].waitForExistence(timeout: 2))
        sleep(1)
        let paused = found.firstMatch.label
        sleep(2)
        XCTAssert(app.staticTexts[paused].exists)
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Paused at LED")).firstMatch.exists)
        keepScreenshot("map-capture-paused")
        app.buttons["Resume"].tap()
        XCTAssert(app.staticTexts[paused].waitForNonExistence(timeout: 5))
        let cancel = app.buttons.matching(identifier: "Cancel").allElementsBoundByIndex.first(where: \.isHittable)
        XCTAssertNotNil(cancel)
        cancel?.tap()
        XCTAssert(app.navigationBars["Map"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["Open Camera"].waitForNonExistence(timeout: 5))
    }

    func testSaysHowManyLEDsNoScanFound() {
        let app = XCUIApplication.demo()
        app.buttons["Map"].firstMatch.tap()
        let tree = row(app, "Christmas Tree", saying: "Mapped in 3D")
        XCTAssert(tree.waitForExistence(timeout: 5))
        tree.tap()
        app.buttons["Open Camera"].tap()
        XCTAssert(app.buttons["Start Scan 1"].waitForExistence(timeout: 5))
        app.buttons["Start Scan 1"].tap()
        let unfound = NSPredicate(format: "label MATCHES %@", "Scan 1 done\\. [0-9]+ LEDs haven't been found yet\\. They're lit red on the tree\\. .*")
        XCTAssert(app.staticTexts.matching(unfound).firstMatch.waitForExistence(timeout: 180))
        XCTAssert(app.staticTexts["From the right"].exists)
        XCTAssertFalse(app.buttons["Done"].exists)
        keepScreenshot("map-capture-unfound")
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
