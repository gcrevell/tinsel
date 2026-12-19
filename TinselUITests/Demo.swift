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

    @MainActor func waitUntil(_ element: XCUIElement, is value: String) -> Bool {
        let expectation = XCTNSPredicateExpectation(predicate: NSPredicate(format: "value == %@", value), object: element)
        return XCTWaiter().wait(for: [expectation], timeout: 5) == .completed
    }
}

extension XCUIElement {
    /// Drags `list` up a little at a time until this element can be tapped. A swipe flicks a long list past it.
    /// The drag runs down the list's left edge, clear of its sliders.
    @MainActor func scrollIntoView(in list: XCUIElement) {
        for _ in 0..<12 where !isHittable {
            list.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.8)).press(
                forDuration: 0.05, thenDragTo: list.coordinate(withNormalizedOffset: CGVector(dx: 0.03, dy: 0.45)),
                withVelocity: .slow, thenHoldForDuration: 0.1)
        }
    }
}
