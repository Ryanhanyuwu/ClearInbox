import XCTest
import IdentityLookup
@testable import ClearInbox

final class MessageRoutingTests: XCTestCase {
    private func check(_ text: String, _ expected: MessageCategory, _ action: ILMessageFilterAction,
                       file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(Filter.check("sender", text, Policy()).category, expected, file: file, line: line)
        let response = AppleMessagesAdapter.response(sender: "sender", body: text, policy: Policy())
        XCTAssertEqual(response.action, action, file: file, line: line)
    }

    func testSpam() {
        check("Congratulations! You won! Claim your prize now.", .junk, .junk)
    }

    func testPersonal() {
        check("See you at dinner tonight", .legitimate, .allow)
    }

    func testCode() {
        check("Your verification code is 123456. Never share it.", .transaction, .transaction)
    }

    func testReminder() {
        check("Appointment reminder for Tuesday at noon", .transaction, .transaction)
    }

    func testPromotion() {
        check("Save 20% off today. Shop now https://example.invalid", .promotion, .promotion)
    }

    func testPhishingPrecedesCategory() {
        check("Your appointment is pending. Verify your password https://example.invalid", .junk, .junk)
    }

    func testUncertain() {
        check("Reference 123", .uncertain, .allow)
        check("https://example.invalid", .uncertain, .allow)
    }

    func testMissingSender() {
        for sender: String? in [nil, "", "  "] {
            XCTAssertEqual(AppleMessagesAdapter.response(sender: sender, body: "Claim your prize", policy: Policy()).action, .allow)
        }
    }

    func testMissingBody() {
        for body: String? in [nil, "", " \n"] {
            XCTAssertEqual(AppleMessagesAdapter.response(sender: "sender", body: body, policy: Policy()).action, .allow)
        }
    }

    func testClassificationFailure() {
        enum Failure: Error { case unavailable }
        let response = AppleMessagesAdapter.response(sender: "sender", body: "Test", policy: Policy()) { _, _, _ in
            throw Failure.unavailable
        }
        XCTAssertEqual(response.action, .allow)
    }
}
