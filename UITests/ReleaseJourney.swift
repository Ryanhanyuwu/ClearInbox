import XCTest

final class ReleaseJourney: XCTestCase {
    @MainActor
    func testNavigationAndAccessibleControls() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-completedWelcome", "YES", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let tabs = app.tabBars.buttons
        XCTAssertTrue(tabs["Home"].waitForExistence(timeout: 30))
        try app.performAccessibilityAudit(for: [.sufficientElementDescription])
        for title in ["Activity", "Rules", "Analyze", "Settings"] {
            tabs[title].tap()
            XCTAssertTrue(app.navigationBars[title].waitForExistence(timeout: 10))
        }
        app.buttons["Integrations"].firstMatch.tap()
        XCTAssertTrue(app.navigationBars["Integrations"].waitForExistence(timeout: 10))
    }
}
