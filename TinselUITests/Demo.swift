import XCTest

extension XCUIApplication {
    /// Every UI test runs on the demo lights, so tapping through Tinsel never changes a real light.
    static func demo(unplugging hosts: [String] = [], noLights: Bool = false) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demo"] + hosts.flatMap { ["-unplug", $0] } + (noLights ? ["-no-lights"] : [])
        app.launch()
        return app
    }
}

extension XCTestCase {
    /// Keeps a screenshot in the test results, for PRs and the README.
    @MainActor func keepScreenshot(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Goes back to the lights list on an iPhone, or opens it over the light's page on an iPad in portrait.
    @MainActor func showLightsList(_ app: XCUIApplication) {
        if !app.navigationBars["Lights"].exists {
            app.navigationBars.buttons.firstMatch.tap()
        }
    }

    /// Picks `item`, like "Add Light" or "New Group", from the Add menu on the lights list.
    @MainActor func add(_ item: String, in app: XCUIApplication) {
        app.navigationBars["Lights"].buttons["Add"].tap()
        app.buttons[item].tap()
    }

    @MainActor func row(_ name: String, in app: XCUIApplication) -> XCUIElement {
        app.cells.containing(.switch, identifier: name).firstMatch
    }

    @MainActor func waitUntil(_ element: XCUIElement, is value: String) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: 5) == .completed
    }
}
