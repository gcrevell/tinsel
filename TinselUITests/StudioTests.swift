import XCTest

@MainActor
final class StudioTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    func testPreviewsTheChosenEffectOnTheFirstGroup() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        let target = app.buttons["Play On"]
        XCTAssert(target.waitForExistence(timeout: 5))
        XCTAssertEqual(target.value as? String, "Christmas Tree")
        XCTAssert(app.otherElements["3D preview of every LED. Drag sideways to turn it."].waitForExistence(timeout: 5))
        XCTAssert(app.buttons["Rainbow"].isSelected)
        app.buttons["Spiral"].tap()
        XCTAssert(app.buttons["Spiral"].isSelected)
        XCTAssertFalse(app.buttons["Rainbow"].isSelected)
        keepScreenshot("studio")
    }

    func testKeepsTheEffectOnAnotherLight() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        app.buttons["Spiral"].tap()
        let target = app.buttons["Play On"]
        target.tap()
        app.buttons["Porch"].tap()
        XCTAssertEqual(target.value as? String, "Porch")
        XCTAssert(app.buttons["Spiral"].isSelected)
        XCTAssert(app.otherElements["3D preview of every LED. Drag sideways to turn it."].waitForExistence(timeout: 5))
    }

    func testPausesAndScrubsThePreview() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        app.buttons["Spiral"].tap()
        let pause = app.buttons["Pause"]
        XCTAssert(pause.waitForExistence(timeout: 5))
        pause.tap()
        let playhead = app.sliders["Playhead"]
        let paused = playhead.value as? String
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "A second passes")], timeout: 1)
        XCTAssertEqual(playhead.value as? String, paused, "The preview kept playing.")
        playhead.adjust(toNormalizedSliderPosition: 0.6)
        XCTAssertNotEqual(playhead.value as? String, paused)
        keepScreenshot("studio-transport")
        app.buttons["Play"].tap()
        XCTAssert(pause.exists)
    }

    func testSpinsTheStageWhilePaused() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        let stage = app.otherElements["3D preview of every LED. Drag sideways to turn it."]
        XCTAssert(stage.waitForExistence(timeout: 5))
        app.buttons["Pause"].tap()
        let still = stage.screenshot().pngRepresentation
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "Half a second passes")], timeout: 0.5)
        XCTAssertEqual(stage.screenshot().pngRepresentation, still, "The paused stage moved.")
        let spin = app.switches["Spin"]
        spin.tap()
        XCTAssertEqual(spin.value as? String, "1")
        _ = XCTWaiter.wait(for: [XCTestExpectation(description: "Half a second passes")], timeout: 0.5)
        XCTAssertNotEqual(stage.screenshot().pngRepresentation, still, "The stage didn't spin.")
        keepScreenshot("studio-spin")
    }

    func testKeepsEachEffectsSettings() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        app.buttons["Sweep"].tap()
        let direction = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Direction'")).firstMatch
        XCTAssert(direction.waitForExistence(timeout: 5))
        direction.tap()
        app.buttons["Around"].tap()
        XCTAssertEqual(direction.label, "Direction, Around")
        let list = app.collectionViews.firstMatch
        let width = app.sliders["Band width"]
        width.scrollIntoView(in: list)
        XCTAssertEqual(width.value as? String, "0.25")
        width.adjust(toNormalizedSliderPosition: 0.9)
        let widened = width.value as? String
        XCTAssertNotEqual(widened, "0.25")
        keepScreenshot("studio-settings")
        list.swipeDown()
        app.buttons["Rainbow"].tap()
        XCTAssertEqual(direction.label, "Direction, Up")
        app.buttons["Sweep"].tap()
        XCTAssertEqual(direction.label, "Direction, Around")
        width.scrollIntoView(in: list)
        XCTAssertEqual(width.value as? String, widened)
    }

    func testSaysWhyCodeDoesntRun() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        app.buttons["Code"].tap()
        let source = app.textViews["Function body"]
        source.scrollIntoView(in: app.collectionViews.firstMatch)
        XCTAssert(source.isHittable)
        source.coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0)).withOffset(CGVector(dx: 2, dy: 12)).tap()
        source.typeText("return [glow, 0, 0]\n")
        let problem = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'glow'")).firstMatch
        XCTAssert(problem.waitForExistence(timeout: 5), "The stage didn't say why the code can't run.")
        keepScreenshot("studio-code")
    }

    func testSizesTheMovieToTheLightsFreeSpace() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        app.buttons["Spiral"].tap()
        let list = app.collectionViews.firstMatch
        let budget = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '90 frames, 3% of the free space'")).firstMatch
        budget.scrollIntoView(in: list)
        XCTAssert(budget.isHittable)
        XCTAssertEqual(app.textFields["Name"].value as? String, "Spiral")
        app.steppers.matching(NSPredicate(format: "label BEGINSWITH 'Length'")).buttons["Increment"].tap()
        XCTAssert(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH '105 frames, 4% of the free space'")).firstMatch.exists)
        keepScreenshot("studio-movie")
    }

    func testUploadsTheMovieAndPlaysIt() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        app.buttons["Spiral"].tap()
        let upload = app.buttons["Upload to Lights"]
        let list = app.collectionViews.firstMatch
        upload.scrollIntoView(in: list)
        upload.tap()
        let playing = app.staticTexts["“Spiral” is playing on Christmas Tree, and keeps playing after you close Tinsel."]
        XCTAssert(playing.waitForExistence(timeout: 15), "The upload didn't finish.")
        keepScreenshot("studio-upload")
        app.buttons["Lights"].firstMatch.tap()
        app.staticTexts["Christmas Tree"].tap()
        XCTAssert(app.staticTexts["Spiral · 80%"].waitForExistence(timeout: 5), "The tree isn't playing Spiral.")
    }

    func testPlaysLiveUntilYouLeaveTheStudio() {
        let app = XCUIApplication.demo()
        app.buttons["Studio"].firstMatch.tap()
        app.buttons["Spiral"].tap()
        let live = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Live'")).firstMatch
        let list = app.collectionViews.firstMatch
        live.scrollIntoView(in: list)
        XCTAssert(live.label.contains("Plays on Christmas Tree as you edit"))
        live.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let playing = app.switches.matching(NSPredicate(format: "label CONTAINS 'Playing on Christmas Tree'")).firstMatch
        XCTAssert(playing.waitForExistence(timeout: 5), "Live didn't start.")
        keepScreenshot("studio-live")
        app.buttons["Lights"].firstMatch.tap()
        app.staticTexts["Christmas Tree"].tap()
        XCTAssert(app.staticTexts["Glow · 80%"].waitForExistence(timeout: 5), "The tree didn't go back to Glow.")
    }

    func testAsksForALightFirst() {
        let app = XCUIApplication.demo(noLights: true)
        app.buttons["Studio"].firstMatch.tap()
        XCTAssert(app.staticTexts["Add a light on the Lights tab to design a pattern for it."].waitForExistence(timeout: 5))
    }
}
