import XCTest

final class HostFlowTests: XCTestCase {
    @MainActor
    func testPairStartContinueAndOpenChanges() throws {
        continueAfterFailure = false
        let app = turnedApp()
        app.launchEnvironment["LITTER_PAIRING_LINK"] = try setting("LITTER_PAIRING_LINK")
        app.launch()
        answerNotificationQuestion()

        let newThread = app.buttons["New Thread"].firstMatch
        XCTAssertTrue(newThread.waitForExistence(timeout: 30))
        newThread.tap()
        send("Reply with only the product of 127 and 43, as digits without a separator.", in: app)
        XCTAssertTrue(app.buttons["Thread Menu"].waitForExistence(timeout: 60))
        XCTAssertTrue(reply("5461", in: app).waitForExistence(timeout: 180))

        send("Now reply with only the sum of 1000 and 234, as digits without a separator.", in: app)
        XCTAssertTrue(reply("1234", in: app).waitForExistence(timeout: 180))

        app.buttons["Thread Menu"].tap()
        app.buttons["Changes"].tap()
        XCTAssertTrue(app.navigationBars["Changes"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Working tree"].waitForExistence(timeout: 10))
    }

    @MainActor
    func testTheSavedThreadReadsWithoutTheComputer() throws {
        continueAfterFailure = false
        let app = turnedApp()
        app.launch()
        openThread(try setting("LITTER_THREAD_TITLE"), in: app)
        XCTAssertTrue(reply("1234", in: app).waitForExistence(timeout: 20))
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCTAssertTrue(app.searchFields.firstMatch.isHittable)
        }
        let unreachable = app.buttons.matching(NSPredicate(format: "label ENDSWITH %@", "is unreachable")).firstMatch
        XCTAssertTrue(unreachable.waitForExistence(timeout: 60))
    }

    @MainActor
    func testTheThreadContinuesOnceTheComputerIsBack() throws {
        continueAfterFailure = false
        let app = turnedApp()
        app.launch()
        openThread(try setting("LITTER_THREAD_TITLE"), in: app)
        send("Reply with only the product of 111 and 7, as digits without a separator.", in: app)
        XCTAssertTrue(reply("777", in: app).waitForExistence(timeout: 180))
    }

    @MainActor
    private func setting(_ name: String) throws -> String {
        guard let value = ProcessInfo.processInfo.environment[name] else {
            throw XCTSkip("tools/flow/ios.sh sets \(name) and runs the host this test talks to.")
        }
        return value
    }

    @MainActor
    private func turnedApp() -> XCUIApplication {
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft
        }
        return XCUIApplication()
    }

    @MainActor
    private func openThread(_ title: String, in app: XCUIApplication) {
        let row = app.staticTexts[title].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 30))
        row.tap()
    }

    @MainActor
    private func send(_ text: String, in app: XCUIApplication) {
        let composer = app.textViews["composer"]
        XCTAssertTrue(composer.waitForExistence(timeout: 20))
        composer.tap()
        composer.typeText(text)
        app.buttons["Send"].tap()
    }

    @MainActor
    private func reply(_ digits: String, in app: XCUIApplication) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", digits)).firstMatch
    }

    @MainActor
    private func answerNotificationQuestion() {
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 30) {
            allow.tap()
        }
    }
}
