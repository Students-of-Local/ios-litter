import XCTest

final class PairScreenTests: XCTestCase {
    @MainActor
    func testLaunchWithoutAHostShowsThePairScreen() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launch()
        let sentence = "Scan the code from Local Studio: Settings > Phone > Pair a Phone."
        XCTAssertTrue(app.staticTexts[sentence].waitForExistence(timeout: 20))
        XCTAssertTrue(app.buttons["Paste Link"].isEnabled)
    }

    @MainActor
    func testALinkFromOutsideWaitsForATap() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        let route = "ws://127.0.0.1:1"
        let key = String(repeating: "k", count: 43)
        let code = String(repeating: "c", count: 43)
        app.open(try XCTUnwrap(URL(string: "localstudio://pair?k=\(key)&c=\(code)&n=workstation&u=ws%3A%2F%2F127.0.0.1%3A1")))
        XCTAssertTrue(app.staticTexts[route].waitForExistence(timeout: 30))
        XCTAssertFalse(app.staticTexts["Pairing\u{2026}"].exists)
        app.buttons["Pair"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Paste Link"].waitForExistence(timeout: 20))
    }
}
