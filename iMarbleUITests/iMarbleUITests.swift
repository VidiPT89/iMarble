import XCTest

/// Smoke flows on the simulator. `-uiTesting` opens in English, with a clean
/// pouch and records in a separate store, and skips the opening presentation.
final class iMarbleUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-uiTesting"]
        app.launch()
    }

    func testHomeShowsTheMainButtons() {
        XCTAssertTrue(app.buttons["play"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["nav.modes"].exists)
        XCTAssertTrue(app.buttons["nav.collection"].exists)
        XCTAssertTrue(app.buttons["nav.records"].exists)
        XCTAssertTrue(app.buttons["settingsGear"].exists)
    }

    func testStartAMatchPauseAndLeave() {
        app.buttons["nav.modes"].tap()
        let ring = app.buttons["mode.ring"]
        XCTAssertTrue(ring.waitForExistence(timeout: 5))
        ring.tap()
        XCTAssertTrue(app.staticTexts["Rules"].waitForExistence(timeout: 5))
        app.buttons["startMatch"].tap()
        XCTAssertTrue(app.staticTexts["Your turn"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Your shooter"].exists, "The shooter is a VoiceOver button on your turn")
        app.buttons["pause"].tap()
        XCTAssertTrue(app.buttons["Resume"].waitForExistence(timeout: 3))
        app.buttons["Leave"].tap()
        XCTAssertTrue(app.buttons["play"].waitForExistence(timeout: 5))
    }

    func testThreeHolesStartsAndShowsTheRun() {
        app.buttons["nav.modes"].tap()
        let covas = app.buttons["mode.covas"]
        XCTAssertTrue(covas.waitForExistence(timeout: 5))
        covas.tap()
        app.buttons["startMatch"].tap()
        // Who starts is a toss: either side may be on turn.
        let mine = app.staticTexts["Your turn"], theirs = app.staticTexts["Rival's turn"]
        XCTAssertTrue(mine.waitForExistence(timeout: 5) || theirs.exists)
        // On your turn the caption names the next hole.
        if app.buttons["Your shooter"].waitForExistence(timeout: 20) {
            XCTAssertTrue(app.staticTexts["Next: hole 1"].waitForExistence(timeout: 3))
        }
        app.buttons["pause"].tap()
        app.buttons["Leave"].tap()
        XCTAssertTrue(app.buttons["play"].waitForExistence(timeout: 5))
    }

    func testPullAndReleasePlaysATurn() {
        app.buttons["play"].tap()
        let shooter = app.buttons["Your shooter"]
        XCTAssertTrue(shooter.waitForExistence(timeout: 5))
        XCTAssertLessThan(shooter.frame.width, 80, "The VoiceOver element is the shooter, not the whole board")
        // Touch the shooter, pull it back (down) and let go: it shoots up the board.
        let start = shooter.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = start.withOffset(CGVector(dx: 0, dy: 120))
        start.press(forDuration: 0.1, thenDragTo: end)
        // While the marbles roll there is nothing to aim.
        let gone = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: shooter)
        wait(for: [gone], timeout: 3)
        // Then the turn resolves: the rival plays, or you shoot again from where you stopped.
        let rival = app.staticTexts["Rival's turn"]
        let deadline = Date().addingTimeInterval(15)
        while Date() < deadline && !rival.exists && !shooter.exists { usleep(200_000) }
        XCTAssertTrue(rival.exists || shooter.exists)
    }

    func testLanguageAndAppearanceApplyImmediately() {
        app.buttons["settingsGear"].tap()
        XCTAssertTrue(app.buttons["Português"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Dark"].exists)
        XCTAssertTrue(app.buttons["Light"].exists)
        XCTAssertTrue(app.buttons["System"].exists)
        app.buttons["Português"].tap()
        XCTAssertTrue(app.buttons["Escuro"].waitForExistence(timeout: 3), "The sheet itself switches language")
        app.buttons["Claro"].tap()
        XCTAssertTrue(app.staticTexts["Developed by David Arsénio Martins"].exists)
        app.buttons["closeSettings"].tap()
        XCTAssertTrue(app.buttons["nav.modes"].waitForExistence(timeout: 3))
        XCTAssertTrue(app.buttons["nav.modes"].label.contains("Modalidades"))
    }

    func testCollectionStartsWithTwoMarbles() {
        app.buttons["nav.collection"].tap()
        XCTAssertTrue(app.buttons["Milk"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Amber"].exists)
        XCTAssertEqual(app.buttons["Amber"].value as? String, "In use")
    }

    func testRecordsAreEmptyOnAFreshStore() {
        app.buttons["nav.records"].tap()
        XCTAssertTrue(app.staticTexts["No hands yet."].waitForExistence(timeout: 5))
    }

    func testLandscapeOnIPadKeepsEverythingReachable() throws {
        guard UIDevice.current.userInterfaceIdiom == .pad else { throw XCTSkip("iPad only") }
        XCUIDevice.shared.orientation = .landscapeLeft
        sleep(2) // let the rotation finish
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(app.buttons["play"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["play"].isHittable)
        XCTAssertTrue(app.buttons["nav.records"].isHittable)
        attach("landscape-home")
        app.buttons["play"].tap()
        XCTAssertTrue(app.buttons["Your shooter"].waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertTrue(app.buttons["pause"].isHittable)
        attach("landscape-match")
    }

    private func attach(_ name: String) {
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
    }
}
