import XCTest

@MainActor
final class AddLightTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testSaysWhyItCouldntAddALight() {
        let app = XCUIApplication.demo()
        app.buttons["Add Light"].tap()
        let address = app.textFields.firstMatch
        XCTAssert(address.waitForExistence(timeout: 5))
        address.tap()
        address.typeText("demo-attic")
        app.buttons["Add"].tap()
        let problem = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "No light answered at demo-attic.")).firstMatch
        XCTAssert(problem.waitForExistence(timeout: 5))
        keepScreenshot("add-light-problem")
    }

    func testClosesOnceTheLightIsAdded() {
        let app = XCUIApplication.demo()
        app.buttons["Add Light"].tap()
        let address = app.textFields.firstMatch
        XCTAssert(address.waitForExistence(timeout: 5))
        address.tap()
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
        address.tap()
        address.typeText("demo-porch\n")
        XCTAssert(app.staticTexts["Porch"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.navigationBars["Add Light"].exists)
        XCTAssertFalse(app.staticTexts["No Lights Yet"].exists)
    }

    func testAddsALightFoundOnTheNetwork() {
        let app = XCUIApplication.demo(noLights: true)
        app.navigationBars["Lights"].buttons["Add Light"].tap()
        let porch = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Porch'")).firstMatch
        XCTAssert(porch.waitForExistence(timeout: 5), "The demo's Porch wasn't found.")
        porch.tap()
        XCTAssertEqual(app.textFields.firstMatch.value as? String, "demo-porch")
        XCTAssert(porch.isSelected)
        keepScreenshot("add-light-found")
        app.buttons["Add"].tap()
        XCTAssert(app.navigationBars["Add Light"].waitForNonExistence(timeout: 5), "Adding Porch didn't close the sheet.")
        XCTAssert(app.staticTexts["Porch"].exists)
    }
}
