import XCTest
import SwiftUI
@testable import ClearInbox

final class ReleaseTests: XCTestCase {
    func testResourceAndEventBounds() {
        XCTAssertNotNil(Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        XCTAssertEqual(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String, "1.0.0")
        let body = String(repeating: "💬", count: 16385)
        XCTAssertEqual(AppleMessagesAdapter.incoming(sender: "store", body: body, policy: Policy()).reason, .classificationFailed)
        XCTAssertFalse(AppleMessagesAdapter.incoming(sender: String(repeating: "a", count: 513), body: "Shop now", policy: Policy(sensitivity: 2)).junk)
    }

    @MainActor
    func testSetupRendering() throws {
        // NavigationStack and ScrollView need a live UIKit hierarchy.
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        let window = UIWindow(windowScene: scene)
        window.frame = CGRect(x: 0, y: 0, width: 375, height: 812)
        defer { window.isHidden = true }
        var renders = [Data]()
        for style in [UIUserInterfaceStyle.light, .dark] {
            let host = UIHostingController(rootView: NavigationStack {
                SetupGuide(welcome: true)
            }.dynamicTypeSize(.accessibility2))
            window.overrideUserInterfaceStyle = style
            window.rootViewController = host
            window.isHidden = false
            window.layoutIfNeeded()
            XCTAssertEqual(host.traitCollection.userInterfaceStyle, style)
            let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                XCTAssertTrue(window.drawHierarchy(in: window.bounds, afterScreenUpdates: true))
            }
            renders.append(try XCTUnwrap(image.pngData()))
            let attachment = XCTAttachment(image: image)
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        XCTAssertFalse(renders[0] == renders[1], "Setup should render differently in dark mode")
    }

    func testWarmClassificationCost() throws {
        let message = "Save 20% off today. Shop now https://example.invalid"
        XCTAssertNotNil(Filter.check("store", message, Policy()).prediction)
        measure(metrics: [XCTClockMetric(), XCTMemoryMetric()]) {
            for _ in 0..<100 {
                autoreleasepool { _ = Filter.check("store", message, Policy()) }
            }
        }
    }
}
