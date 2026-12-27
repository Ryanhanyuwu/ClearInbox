import XCTest

final class ReleaseJourney: XCTestCase {
    @MainActor
    func testNavigationAndAccessibleControls() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-completedWelcome", "YES", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        let device = XCUIDevice.shared
        let previous = device.appearance
        defer { device.appearance = previous }
        device.appearance = .light
        app.launch()
        let tabs = app.tabBars.buttons
        XCTAssertTrue(tabs["Home"].waitForExistence(timeout: 30))
        try app.performAccessibilityAudit(for: [.sufficientElementDescription])
        XCTAssertTrue(app.descendants(matching: .any)["setup.light"].firstMatch.waitForExistence(timeout: 10))
        app.terminate()
        device.appearance = .dark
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
