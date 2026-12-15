import XCTest

@MainActor
final class GroupTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    private func editor(_ app: XCUIApplication) -> XCUIElement {
        app.collectionViews.containing(.textField, identifier: "Group Name").firstMatch
    }

    func testMakesAGroupWithALightFromAnother() {
        let app = XCUIApplication.demo()
        XCTAssert(app.navigationBars["Lights"].waitForExistence(timeout: 5))
        add("New Group", in: app)
        let editor = editor(app)
        XCTAssert(editor.waitForExistence(timeout: 5))
        editor.textFields["Group Name"].tap()
        editor.textFields["Group Name"].typeText("Front")
        XCTAssertEqual(editor.buttons["Tree Left"].value as? String, "400 LEDs · In Christmas Tree")
        editor.buttons["Window"].tap()
        XCTAssertFalse(app.buttons["Save"].isEnabled, "A group of one light can be saved.")
        editor.buttons["Tree Left"].tap()
        XCTAssert(editor.buttons["Tree Left"].isSelected)
        XCTAssert(editor.staticTexts["2 lights · 650 LEDs. Christmas Tree is deleted, since only one of its lights would be left."].exists)
        keepScreenshot("new-group")
        app.buttons["Save"].tap()
        XCTAssert(row("Front", in: app).staticTexts["2 lights · 650 LEDs"].waitForExistence(timeout: 5))
        XCTAssertFalse(row("Christmas Tree", in: app).exists)
        XCTAssert(row("Tree Left", in: app).staticTexts["400 LEDs · Front"].exists)
        XCTAssert(row("Tree Right", in: app).staticTexts["400 LEDs"].exists)
        keepScreenshot("lights-with-new-group")
    }

    func testSaysWhichLightsLeaveAGroupThatKeepsTwo() {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        app.buttons["Edit Group"].tap()
        let editor = editor(app)
        XCTAssert(editor.waitForExistence(timeout: 5))
        editor.buttons["Window"].tap()
        app.buttons["Save"].tap()
        XCTAssert(editor.waitForNonExistence(timeout: 5))
        showLightsList(app)
        add("New Group", in: app)
        XCTAssert(editor.waitForExistence(timeout: 5))
        editor.textFields["Group Name"].tap()
        editor.textFields["Group Name"].typeText("Front")
        editor.buttons["Window"].tap()
        editor.buttons["Porch"].tap()
        XCTAssert(editor.staticTexts["2 lights · 450 LEDs. Window leaves Christmas Tree."].exists)
        app.buttons["Save"].tap()
        XCTAssert(row("Christmas Tree", in: app).staticTexts["2 lights · 800 LEDs"].waitForExistence(timeout: 5))
    }

    func testSaysWhenANewGroupTakesAllOfAnothersLights() {
        let app = XCUIApplication.demo()
        XCTAssert(app.navigationBars["Lights"].waitForExistence(timeout: 5))
        add("New Group", in: app)
        let editor = editor(app)
        XCTAssert(editor.waitForExistence(timeout: 5))
        editor.textFields["Group Name"].tap()
        editor.textFields["Group Name"].typeText("Tree")
        editor.buttons["Tree Left"].tap()
        editor.buttons["Tree Right"].tap()
        XCTAssert(editor.staticTexts["2 lights · 800 LEDs. Christmas Tree is deleted, since all its lights move here."].exists)
        keepScreenshot("new-group-takes-all")
        app.buttons["Save"].tap()
        XCTAssert(row("Tree", in: app).staticTexts["2 lights · 800 LEDs"].waitForExistence(timeout: 5))
        XCTAssertFalse(row("Christmas Tree", in: app).exists)
    }

    func testEditsAGroup() {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        app.buttons["Edit Group"].tap()
        let editor = editor(app)
        XCTAssert(editor.waitForExistence(timeout: 5))
        XCTAssertEqual(editor.textFields["Group Name"].value as? String, "Christmas Tree")
        XCTAssert(editor.buttons["Tree Left"].isSelected)
        XCTAssertEqual(editor.buttons["Tree Left"].value as? String, "400 LEDs")
        editor.buttons["Porch"].tap()
        XCTAssert(editor.staticTexts["3 lights · 1,000 LEDs."].exists)
        keepScreenshot("edit-group")
        app.buttons["Save"].tap()
        XCTAssert(editor.waitForNonExistence(timeout: 5))

        app.buttons["Edit Group"].tap()
        XCTAssert(editor.buttons["Porch"].waitForExistence(timeout: 5))
        XCTAssert(editor.buttons["Porch"].isSelected, "Porch wasn't saved in the group.")
    }

    func testDeletesAGroupFromItsEditor() throws {
        let app = XCUIApplication.demo()
        app.staticTexts["Christmas Tree"].tap()
        app.buttons["Edit Group"].tap()
        let delete = editor(app).buttons["Delete Group"]
        XCTAssert(delete.waitForExistence(timeout: 5))
        delete.tap()
        XCTAssert(app.staticTexts["Delete Christmas Tree?"].waitForExistence(timeout: 5))
        keepScreenshot("delete-group")
        try XCTUnwrap(app.buttons.matching(identifier: "Delete Group").allElementsBoundByIndex.first { $0.frame != delete.frame },
            "There's no Delete Group button in the confirmation.").tap()
        XCTAssert(app.navigationBars["Lights"].waitForExistence(timeout: 5), "The deleted group's page is still open.")
        XCTAssertFalse(row("Christmas Tree", in: app).exists)
        XCTAssert(row("Tree Left", in: app).staticTexts["400 LEDs"].exists)
    }

    func testCantMakeAGroupWithoutTwoLights() {
        let app = XCUIApplication.demo(noLights: true)
        XCTAssert(app.navigationBars["Lights"].waitForExistence(timeout: 5))
        app.navigationBars["Lights"].buttons["Add"].tap()
        XCTAssertFalse(app.buttons["New Group"].isEnabled)
    }
}
