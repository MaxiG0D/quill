import XCTest

/// Walks through everything that moves: opening and archiving an email, pinning, starring, sending.
/// CI films it, so each change to the motion can be looked at frame by frame.
@MainActor
final class MotionTests: XCTestCase {
    #if os(iOS)
    func testArchivingAnOpenEmailTakesItsRowOut() throws {
        let app = launch()
        let row = row("Appointment on Tuesday", in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        try XCTSkipUnless(app.buttons["Mailboxes"].exists, "The email opens beside the list here")
        row.tap()
        XCTAssertTrue(app.staticTexts["thread-heading"].firstMatch.waitForExistence(timeout: 10))
        app.buttons["Archive"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
        XCTAssertFalse(self.row("Appointment on Tuesday", in: app).exists)
        app.buttons["Undo"].tap()
        XCTAssertTrue(self.row("Appointment on Tuesday", in: app).waitForExistence(timeout: 5))
    }

    func testOpeningEmailsFromTheList() throws {
        let app = launch()
        XCTAssertTrue(row("Appointment on Tuesday", in: app).waitForExistence(timeout: 20))
        try XCTSkipUnless(app.buttons["Mailboxes"].exists, "The email opens beside the list here")
        for subject in ["Saturday hike", "Appointment on Tuesday", "Lease renewal"] {
            row(subject, in: app).tap()
            XCTAssertTrue(app.staticTexts["thread-heading"].firstMatch.waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 1.5)
            app.navigationBars.buttons.firstMatch.tap()
            XCTAssertTrue(row("Appointment on Tuesday", in: app).waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 1)
        }
    }

    func testDeleteBehindASwipeTakesTheRowOut() {
        let app = launch()
        let row = row("Appointment on Tuesday", in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        let frame = row.frame
        // Rests open on both buttons, then the second one is tapped.
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -150, dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.2)
        Thread.sleep(forTimeInterval: 0.8)
        // The second button from the edge.
        app.coordinate(withNormalizedOffset: .zero)
            .withOffset(CGVector(dx: frame.maxX - 107, dy: frame.midY))
            .tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
        XCTAssertFalse(self.row("Appointment on Tuesday", in: app).exists)
    }

    func testPinAndStarFromTheList() {
        let app = launch()
        let row = row("Appointment on Tuesday", in: app)
        XCTAssertTrue(row.waitForExistence(timeout: 20))
        row.press(forDuration: 1)
        app.buttons["Star"].firstMatch.tap()
        Thread.sleep(forTimeInterval: 1)
        self.row("Appointment on Tuesday", in: app).press(forDuration: 1)
        // Pinned rows carry a "Pin" mark of their own, which can't be tapped.
        app.buttons.matching(identifier: "Pin").allElementsBoundByIndex.first(where: \.isHittable)?.tap()
        Thread.sleep(forTimeInterval: 1.5)
        XCTAssertTrue(self.row("Appointment on Tuesday", in: app).exists)
    }

    func testSendingFromTheComposeButton() {
        let app = launch()
        let compose = app.buttons["Compose"].firstMatch
        XCTAssertTrue(compose.waitForExistence(timeout: 20))
        compose.tap()
        XCTAssertTrue(app.staticTexts["New Message"].firstMatch.waitForExistence(timeout: 10))
        app.typeText("elise@example.com\n")
        let subject = app.textFields["Subject"].firstMatch
        subject.tap()
        subject.typeText("Friday works")
        app.buttons["Send"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
        Thread.sleep(forTimeInterval: 1)
    }

    private func launch() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-QuillScreen", "inbox"]
        app.launch()
        return app
    }

    private func row(_ subject: String, in app: XCUIApplication) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", subject)).firstMatch
    }
    #endif
}
