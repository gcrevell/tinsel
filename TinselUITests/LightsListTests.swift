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

    func testRemovesALight() {
        let app = XCUIApplication.demo()
        let window = row("Window", in: app)
        XCTAssert(window.waitForExistence(timeout: 5))
        window.swipeLeft()
        app.buttons["Remove"].tap()
        XCTAssert(app.staticTexts["The light keeps playing. To control it again, add it by its IP address."].waitForExistence(timeout: 5))
        keepScreenshot("remove-light")
        app.buttons["Remove Light"].tap()
        XCTAssert(window.waitForNonExistence(timeout: 5))
        XCTAssert(row("Porch", in: app).exists)
    }

    func testRemovingATreeLightDeletesTheTree() {
        let app = XCUIApplication.demo()
        let left = row("Tree Left", in: app)
        XCTAssert(left.waitForExistence(timeout: 5))
        left.swipeLeft()
        app.buttons["Remove"].tap()
        let deleted = "Christmas Tree is deleted too, since only one of its lights would be left."
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", deleted)).firstMatch.waitForExistence(timeout: 5))
        keepScreenshot("remove-tree-light")
        app.buttons["Remove Light"].tap()
        XCTAssert(row("Christmas Tree", in: app).waitForNonExistence(timeout: 5))
        XCTAssert(row("Tree Right", in: app).staticTexts["400 LEDs"].exists)
    }

    func testDeletesAGroupAndKeepsItsLights() {
        let app = XCUIApplication.demo()
        let tree = row("Christmas Tree", in: app)
        XCTAssert(tree.waitForExistence(timeout: 5))
        tree.swipeLeft()
        app.buttons["Delete"].tap()
        XCTAssert(app.staticTexts["Its lights stay in Tinsel."].waitForExistence(timeout: 5))
        keepScreenshot("delete-group-swipe")
        app.buttons["Delete Group"].tap()
        XCTAssert(tree.waitForNonExistence(timeout: 5))
        XCTAssert(row("Tree Left", in: app).staticTexts["400 LEDs"].exists)
    }

    func testEmptyPageHasNothingToScroll() {
        let app = XCUIApplication.demo(noLights: true)
        XCTAssert(app.staticTexts["No Lights Yet"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.collectionViews.firstMatch.exists)
        XCTAssertFalse(app.scrollViews.firstMatch.exists)
        keepScreenshot("no-lights")
    }
}
