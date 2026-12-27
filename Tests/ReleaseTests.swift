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
        for scheme in [ColorScheme.light, .dark] {
            let view = NavigationStack { SetupGuide(welcome: true) }
                .environment(\.colorScheme, scheme)
                .dynamicTypeSize(.accessibility2)
                .frame(width: 375, height: 812)
            let image = try XCTUnwrap(ImageRenderer(content: view).uiImage)
            XCTAssertEqual(image.size.width, 375)
            let attachment = XCTAttachment(image: image)
            attachment.lifetime = .keepAlways
            add(attachment)
        }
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
