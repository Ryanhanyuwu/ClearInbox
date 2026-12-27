import XCTest

final class ReleaseJourney: XCTestCase {
    @MainActor
    func testNavigationAndAccessibleControls() throws {
        let app = XCUIApplication()
        let defaults = ["-completedWelcome", "YES", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launchArguments = defaults + ["-appearance", "Light"]
        app.launch()
        let tabs = app.tabBars.buttons
        XCTAssertTrue(tabs["Home"].waitForExistence(timeout: 30))
        try app.performAccessibilityAudit(for: [.sufficientElementDescription])
        XCTAssertTrue(app.descendants(matching: .any)["setup.light"].firstMatch.waitForExistence(timeout: 10))
        app.terminate()
        app.launchArguments = defaults + ["-appearance", "Dark"]
        app.launch()
        XCTAssertTrue(app.navigationBars["ClearInbox"].waitForExistence(timeout: 10))
        try app.performAccessibilityAudit(for: [.sufficientElementDescription])
        XCTAssertTrue(app.descendants(matching: .any)["setup.dark"].firstMatch.waitForExistence(timeout: 10))
        for title in ["Activity", "Rules", "Analyze", "Settings"] {
            tabs[title].tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10))
        }
        let link = app.descendants(matching: .any)["settings.integrations"].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        link.tap()
        XCTAssertTrue(app.navigationBars["Integrations"].waitForExistence(timeout: 10))
    }
}
