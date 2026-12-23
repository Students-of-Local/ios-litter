import XCTest

final class HostFlowTests: XCTestCase {
    @MainActor
    func testPairStartReadAndOpenChanges() throws {
        continueAfterFailure = false
        guard let link = ProcessInfo.processInfo.environment["LITTER_PAIRING_LINK"] else {
            throw XCTSkip("Set LITTER_PAIRING_LINK to a link from local-studio-host --pair.")
        }
        let app = XCUIApplication()
        app.launchEnvironment["LITTER_PAIRING_LINK"] = link
        app.launch()
        answerNotificationQuestion()

        let newThread = app.buttons["New Thread"].firstMatch
        XCTAssertTrue(newThread.waitForExistence(timeout: 30))
        newThread.tap()

        let composer = app.textViews["composer"]
        XCTAssertTrue(composer.waitForExistence(timeout: 10))
        composer.tap()
        composer.typeText("Reply with only the product of 127 and 43, as digits without a separator.")
        app.buttons["Send"].tap()

        let menu = app.buttons["Thread Menu"]
        XCTAssertTrue(menu.waitForExistence(timeout: 60))
        let reply = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "5461")).firstMatch
        XCTAssertTrue(reply.waitForExistence(timeout: 180))

        menu.tap()
        app.buttons["Changes"].tap()
        XCTAssertTrue(app.navigationBars["Changes"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Working tree"].waitForExistence(timeout: 10))
    }

    @MainActor
    private func answerNotificationQuestion() {
        let allow = XCUIApplication(bundleIdentifier: "com.apple.springboard").buttons["Allow"]
        if allow.waitForExistence(timeout: 30) {
            allow.tap()
        }
    }
}
