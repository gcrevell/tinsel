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
        XCTAssert(row(app, "Window", saying: "Mapped flat").exists)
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
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Scan the tree from anywhere you can see it")).firstMatch.exists)
        app.buttons["Cancel"].tap()
        XCTAssert(app.navigationBars["Map"].waitForExistence(timeout: 5))
    }

    func testMapsATreeFromScansTakenAnywhere() {
        let app = XCUIApplication.demo()
        app.buttons["Map"].firstMatch.tap()
        let tree = row(app, "Christmas Tree", saying: "Mapped in 3D")
        XCTAssert(tree.waitForExistence(timeout: 5))
        tree.tap()
        app.buttons["Open Camera"].tap()
        XCTAssert(app.staticTexts["Scan 1"].waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Fit the whole tree in the picture"].exists)
        XCTAssertFalse(app.buttons["Done"].exists)
        XCTAssert(app.staticTexts["Stand just far enough back for the whole tree to fit, and hold the phone still while the lights flash."].exists)
        keepScreenshot("map-capture-ready")
        app.buttons["Start Scan 1"].tap()
        XCTAssert(app.staticTexts["Hold still while the lights flash"].waitForExistence(timeout: 5))
        let photo = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "Photo ([2-9]|1[0-4]) of 14"))
        XCTAssert(photo.firstMatch.waitForExistence(timeout: 30))
        keepScreenshot("map-capture")
        XCTAssert(app.buttons["Start Scan 2"].waitForExistence(timeout: 60))
        let unfound = NSPredicate(
            format: "label MATCHES %@", "Scan 1 done\\. [0-9]+ LEDs haven't been found yet\\. They're lit red on the tree\\. Take a few steps to one side .*")
        XCTAssert(app.staticTexts.matching(unfound).firstMatch.exists)
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]+ of 800 LEDs found")).firstMatch.exists)
        XCTAssert(app.buttons["Done"].exists)
        keepScreenshot("map-capture-next")
        app.buttons["Start Scan 2"].tap()
        XCTAssert(app.buttons["Start Scan 3"].waitForExistence(timeout: 60))
        keepScreenshot("map-capture-done")
        app.buttons["Done"].tap()
        XCTAssert(app.navigationBars["Review Map"].waitForExistence(timeout: 60))
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "[0-9]+ of 800 LEDs seen")).firstMatch.exists)
        XCTAssert(app.staticTexts["Scan 2"].exists)
        let flat = NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@", "The map is flat", "One scan makes a flat map")
        XCTAssertFalse(app.staticTexts.matching(flat).firstMatch.exists)
        keepScreenshot("map-review")
        app.buttons["Options for Scan 1"].tap()
        XCTAssert(app.buttons["Retake Scan 1"].waitForExistence(timeout: 2))
        XCTAssert(app.buttons["Remove Scan 1"].isEnabled)
        keepScreenshot("map-retake-menu")
        app.buttons["Retake Scan 1"].tap()
        XCTAssert(
            app.staticTexts["To replace scan 1, scan again from within a few steps of another scan, so both see many of the same LEDs."]
                .waitForExistence(timeout: 5))
        XCTAssert(app.staticTexts["Scan 1"].exists)
        keepScreenshot("map-retake")
        app.buttons["Start Scan 1"].tap()
        XCTAssert(app.buttons["Start Scan 3"].waitForExistence(timeout: 60))
        app.buttons["Done"].tap()
        XCTAssert(app.navigationBars["Review Map"].waitForExistence(timeout: 60))
        app.buttons["Add Scan"].tap()
        XCTAssert(app.staticTexts["Scan 3"].waitForExistence(timeout: 5))
        app.buttons["Start Scan 3"].tap()
        XCTAssert(app.buttons["Start Scan 4"].waitForExistence(timeout: 60))
        app.buttons["Done"].tap()
        XCTAssert(app.navigationBars["Review Map"].waitForExistence(timeout: 60))
        XCTAssert(app.staticTexts["Scan 3"].exists)
        keepScreenshot("map-review-scans")
        for scan in [3, 2] {
            app.buttons["Options for Scan \(scan)"].tap()
            app.buttons["Remove Scan \(scan)"].tap()
            XCTAssert(app.staticTexts["Scan \(scan)"].waitForNonExistence(timeout: 60))
        }
        XCTAssert(app.staticTexts["One scan makes a flat map. Add a scan from a few steps to one side to give it depth."].exists)
        keepScreenshot("map-review-flat")
        XCTAssert(app.staticTexts["Tree Left and Tree Right keep their old layout too, so you can restore it from Map if this one looks wrong."].exists)
        app.buttons["Save to Lights"].tap()
        XCTAssert(app.navigationBars["Map"].waitForExistence(timeout: 5))
        let mapped = row(app, "Christmas Tree", saying: "Mapped flat")
        XCTAssert(mapped.waitForExistence(timeout: 5))
        keepScreenshot("map-saved")
        mapped.tap()
        XCTAssert(app.navigationBars["Map Christmas Tree"].waitForExistence(timeout: 5))
        app.swipeUp()
        XCTAssert(app.buttons["Restore Old Layout"].waitForExistence(timeout: 2))
        keepScreenshot("map-restore")
        app.buttons["Restore Old Layout"].tap()
        XCTAssert(app.navigationBars["Map"].waitForExistence(timeout: 5))
        XCTAssert(row(app, "Christmas Tree", saying: "Mapped in 3D").waitForExistence(timeout: 5))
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
        let photo = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "Photo ([2-9]|1[0-4]) of 14"))
        XCTAssert(photo.firstMatch.waitForExistence(timeout: 30))
        keepScreenshot("map-capture-tree")
        let cancel = app.buttons.matching(identifier: "Cancel").allElementsBoundByIndex.first(where: \.isHittable)
        XCTAssertNotNil(cancel)
        cancel?.tap()
        XCTAssert(app.navigationBars["Map"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["Open Camera"].waitForNonExistence(timeout: 5))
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
