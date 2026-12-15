import XCTest

@MainActor
final class AddLightTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testSaysWhyItCouldntAddALight() {
        let app = XCUIApplication.demo()
        add("Add Light", in: app)
        let address = app.textFields.firstMatch
        XCTAssert(address.waitForExistence(timeout: 5))
        address.typeText("demo-attic")
        app.navigationBars["Add Light"].buttons["Add"].tap()
        let problem = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "No light answered at demo-attic.")).firstMatch
        XCTAssert(problem.waitForExistence(timeout: 5))
        keepScreenshot("add-light-problem")
    }

    func testClosesOnceTheLightIsAdded() {
        let app = XCUIApplication.demo()
        add("Add Light", in: app)
        let address = app.textFields.firstMatch
        XCTAssert(address.waitForExistence(timeout: 5))
        keepScreenshot("add-light")
        address.typeText("demo-porch\n")
        XCTAssert(app.navigationBars["Lights"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["Add Light"].exists)
    }

    func testAddsTheFirstLightFromTheEmptyPage() throws {
        let app = XCUIApplication.demo(noLights: true)
        let bar = app.navigationBars["Lights"]
        XCTAssert(bar.waitForExistence(timeout: 5))
        let onPage = try XCTUnwrap(app.buttons.matching(identifier: "Add Light").allElementsBoundByIndex
            .first { $0.frame.minY > bar.frame.maxY })
        onPage.tap()
        let address = app.textFields.firstMatch
        XCTAssert(address.waitForExistence(timeout: 5))
        address.typeText("demo-porch\n")
        XCTAssert(app.staticTexts["Porch"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["Add Light"].exists)
        XCTAssertFalse(app.staticTexts["No Lights Yet"].exists)
    }
}
