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

    func testShowsAColorOnAGroupAndTurnsBackOnToIt() {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        XCTAssert(app.staticTexts["Glow · 80%"].waitForExistence(timeout: 5))
        let red = app.buttons["Red"], purple = app.buttons["Purple"]
        XCTAssertFalse(red.isSelected)
        red.tap()
        XCTAssert(app.staticTexts["Color · 80%"].waitForExistence(timeout: 5), "The tree didn't show a color.")
        XCTAssert(red.isSelected, "Red isn't ringed.")
        purple.tap()
        XCTAssert(purple.isSelected, "Purple isn't ringed as soon as it's tapped.")
        XCTAssertFalse(red.isSelected)
        keepScreenshot("tree-purple")
        let power = app.switches["Power"]
        power.switches.firstMatch.tap()
        XCTAssert(app.staticTexts["Color · 80%"].waitForNonExistence(timeout: 5), "The tree didn't turn off.")
        XCTAssertFalse(purple.isSelected, "Purple is still ringed while the tree's off.")
        power.switches.firstMatch.tap()
        XCTAssert(app.staticTexts["Color · 80%"].waitForExistence(timeout: 5), "The tree didn't turn back on to its color.")
        XCTAssert(purple.isSelected)
        showLightsList(app)
        let row = app.cells.containing(.switch, identifier: "Christmas Tree")
        XCTAssert(row.staticTexts["Color · 80%"].waitForExistence(timeout: 5), "The list doesn't show the tree's color.")
    }

    func testShowsAColorFromThePicker() {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        XCTAssert(app.staticTexts["Glow · 80%"].waitForExistence(timeout: 5))
        openPicker(app)
        let hex = app.textFields.matching(NSPredicate(format: "NOT (identifier BEGINSWITH 'slider')")).firstMatch
        hex.tap()
        hex.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 6) + "00DDF4\n")
        XCTAssert(app.staticTexts["Color · 80%"].waitForExistence(timeout: 5), "The tree didn't show the picked color.")
        XCTAssertEqual(sliderValues(app), ["0", "221", "244"], "The picker didn't take the typed color.")
        keepScreenshot("tree-picking")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.2)).tap()
        XCTAssert(app.buttons["Sliders"].waitForNonExistence(timeout: 5), "Tapping outside didn't close the color picker.")
        for name in ["Warm white", "Cool white", "Red", "Orange", "Green", "Blue", "Purple"] {
            XCTAssertFalse(app.buttons[name].isSelected, "\(name) is ringed for a picked color.")
        }
        keepScreenshot("tree-picked")
        app.buttons["Red"].tap()
        XCTAssert(app.buttons["Red"].isSelected)
        openPicker(app)
        XCTAssertEqual(sliderValues(app), ["224", "16", "47"], "The picker doesn't open on the tree's color.")
    }

    func testPlaysAnEffectOnAGroupAndTurnsBackOnToIt() {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        XCTAssert(app.staticTexts["Glow · 80%"].waitForExistence(timeout: 5))
        let effect = app.buttons["Effect 3"]
        XCTAssert(effect.waitForExistence(timeout: 5), "The tree's effects didn't load.")
        XCTAssertFalse(effect.isSelected)
        effect.tap()
        XCTAssert(effect.isSelected, "Effect 3 isn't ringed as soon as it's tapped.")
        XCTAssert(app.staticTexts["Effect · 80%"].waitForExistence(timeout: 5), "The tree didn't play the effect.")
        XCTAssert(effect.isSelected)
        keepScreenshot("tree-effect")
        let power = app.switches["Power"].switches.firstMatch
        power.tap()
        XCTAssert(app.staticTexts["Effect · 80%"].waitForNonExistence(timeout: 5), "The tree didn't turn off.")
        XCTAssertFalse(effect.isSelected, "Effect 3 is still ringed while the tree's off.")
        power.tap()
        XCTAssert(app.staticTexts["Effect · 80%"].waitForExistence(timeout: 5), "The tree didn't turn back on to its effect.")
        XCTAssert(effect.isSelected)
        app.buttons["Red"].tap()
        XCTAssertFalse(effect.isSelected, "Effect 3 is still ringed once a color's tapped.")
        XCTAssert(app.staticTexts["Color · 80%"].waitForExistence(timeout: 5))
    }

    func testRingsTheEffectALightIsPlaying() {
        let app = XCUIApplication.demo()
        app.staticTexts["Porch"].tap()
        XCTAssert(app.staticTexts["Effect · 80%"].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["Effect 1"].waitForExistence(timeout: 5), "The porch's effects didn't load.")
        XCTAssert(app.buttons["Effect 1"].isSelected, "The porch's effect isn't ringed.")
        app.swipeUp()
        keepScreenshot("porch-effects")
    }

    func testPlaysAMovieOnAGroup() {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        XCTAssert(app.staticTexts["Glow · 80%"].waitForExistence(timeout: 5))
        app.swipeUp()
        let glow = app.buttons["Glow"], candyCane = app.buttons["Candy Cane"]
        XCTAssert(candyCane.waitForExistence(timeout: 5), "The tree's movies didn't load.")
        XCTAssert(glow.isSelected, "Glow isn't marked as playing.")
        let storage = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "3 of 55 movies · 2,820 of 3,000 frames free"))
        XCTAssert(storage.firstMatch.exists, "The storage meter doesn't count the demo's movies.")
        candyCane.tap()
        XCTAssert(candyCane.isSelected, "Candy Cane isn't marked as playing as soon as it's tapped.")
        XCTAssertFalse(glow.isSelected)
        keepScreenshot("tree-movies")
        app.swipeDown()
        XCTAssert(app.staticTexts["Candy Cane · 80%"].waitForExistence(timeout: 5), "The tree didn't play Candy Cane.")
    }

    private func sliderValues(_ app: XCUIApplication) -> [String?] {
        ["Red", "Green", "Blue"].map { app.textFields[$0].value as? String }
    }

    private func openPicker(_ app: XCUIApplication) {
        app.buttons["Custom color"].tap()
        XCTAssert(app.buttons["Sliders"].waitForExistence(timeout: 5), "The color picker didn't open.")
        app.buttons["Sliders"].tap()
    }

    func testShowsALightAndTurnsItsStageWithSidewaysDragsOnly() {
        let app = XCUIApplication.demo()
        app.staticTexts["Window"].tap()
        XCTAssert(waitUntil(app.switches["Power"], is: "1"))
        XCTAssert(app.staticTexts["Warm white · 80%"].waitForExistence(timeout: 5))
        let stage = app.descendants(matching: .any)["3D preview of every LED. Drag sideways to turn it."]
        let facing = stage.screenshot().pngRepresentation
        stage.swipeDown()
        stage.swipeUp()
        app.swipeDown()
        XCTAssert(waitUntil(stage, looksLike: facing), "A drag that starts upwards or downwards turned the stage.")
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
