import XCTest

@MainActor
final class SplitViewTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testOpensALightBesideTheListOnAnIPad() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only an iPad shows the list beside a light.")
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication.demo()
        XCTAssert(app.navigationBars["Lights"].waitForExistence(timeout: 5))
        keepScreenshot("ipad-nothing-chosen")
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssert(app.staticTexts["Choose a Light"].waitForExistence(timeout: 5))
        keepScreenshot("ipad-nothing-chosen-landscape")
        XCUIDevice.shared.orientation = .portrait
        app.staticTexts["Window"].tap()
        XCTAssert(app.navigationBars["Lights"].waitForNonExistence(timeout: 5), "The list still covers the light's page.")
        XCTAssert(waitUntil(app.switches["Power"], is: "1"))
        keepScreenshot("ipad-window")

        XCUIDevice.shared.orientation = .landscapeLeft
        let tree = app.switches["Christmas Tree"]
        XCTAssert(tree.waitForExistence(timeout: 5), "Landscape doesn't show the list beside the light.")
        tree.tap()
        XCTAssert(waitUntil(app.switches["Tree Left"], is: "0"))
        XCTAssert(app.navigationBars["Window"].exists, "Turning a row's switch opened that row.")
        app.switches["Window"].tap()
        XCTAssert(waitUntil(app.switches["Power"], is: "0"))
        app.switches["Window"].tap()
        XCTAssert(waitUntil(app.switches["Power"], is: "1"))
        keepScreenshot("ipad-landscape")
    }

    func testSaysToChooseALightOnceTheListIsClosed() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only an iPad shows the list beside a light.")
        let app = XCUIApplication.demo()
        XCTAssert(app.navigationBars["Lights"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Choose a Light"].exists)
        app.navigationBars["Lights"].buttons["Hide Sidebar"].tap()
        XCTAssert(app.staticTexts["Choose a Light"].waitForExistence(timeout: 5))
        keepScreenshot("ipad-list-closed")
        app.buttons["Show Sidebar"].tap()
        XCTAssert(app.navigationBars["Lights"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["Choose a Light"].exists, "The list covers the message once it's reopened.")
    }

    func testClosesALightsPageOnceItsRemoved() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only an iPad shows the list beside a light.")
        XCUIDevice.shared.orientation = .landscapeLeft
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication.demo()
        XCTAssert(app.staticTexts["Window"].waitForExistence(timeout: 5))
        app.staticTexts["Window"].tap()
        XCTAssert(app.navigationBars["Window"].waitForExistence(timeout: 5))
        row("Window", in: app).swipeLeft()
        app.buttons["Remove"].tap()
        app.buttons["Remove Light"].tap()
        XCTAssert(app.staticTexts["Choose a Light"].waitForExistence(timeout: 5), "The removed light's page is still open.")
    }

    func testSaysToChooseALightWhenOpenedInLandscape() throws {
        try XCTSkipUnless(UIDevice.current.userInterfaceIdiom == .pad, "Only an iPad shows the list beside a light.")
        XCUIDevice.shared.orientation = .landscapeLeft
        addTeardownBlock { @MainActor in XCUIDevice.shared.orientation = .portrait }
        let app = XCUIApplication.demo()
        XCTAssert(app.staticTexts["Choose a Light"].waitForExistence(timeout: 5))
        XCTAssert(app.switches["Christmas Tree"].exists)
    }
}
