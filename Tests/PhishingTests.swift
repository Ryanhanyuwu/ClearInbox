import XCTest
import IdentityLookup
@testable import ClearInbox

final class PhishingTests: XCTestCase {
    func testHostBoundariesAndPaths() throws {
        let genuine = try XCTUnwrap(LinkInspector.parse("HTTPS://HELP.APPLE.COM.:443/reset"))
        XCTAssertEqual(genuine.host, "help.apple.com")
        XCTAssertTrue(genuine.belongs(to: "apple"))
        XCTAssertFalse(genuine.indicators.contains(.misleadingHost))
        let misleading = try XCTUnwrap(LinkInspector.parse("https://apple.com.other.invalid:443/path"))
        XCTAssertFalse(misleading.belongs(to: "apple"))
        XCTAssertTrue(misleading.indicators.contains(.misleadingHost))
        let path = try XCTUnwrap(LinkInspector.parse("https://other.invalid/apple.com?next=paypal.com"))
        XCTAssertFalse(path.belongs(to: "apple"))
        XCTAssertFalse(path.indicators.contains(.misleadingHost))
        XCTAssertFalse(try XCTUnwrap(LinkInspector.parse("https://notapple.com")).belongs(to: "apple"))
    }

    func testAuthorityAndLookalikes() throws {
        let user = try XCTUnwrap(LinkInspector.parse("https://apple.com@other.invalid/reset"))
        XCTAssertEqual(user.host, "other.invalid")
        XCTAssertTrue(user.indicators.contains(.userinfo))
        for raw in ["https://paypa1.invalid", "https://paypall.invalid", "https://micros0ft.invalid"] {
            XCTAssertTrue(Phishing.assess(raw).indicators.contains(.lookalike), raw)
        }
        XCTAssertNil(LinkInspector.parse("https://"))
        XCTAssertNil(LinkInspector.parse("someone@example.invalid"))
        XCTAssertNil(LinkInspector.parse("https://a..invalid"))
    }

    func testInternationalizedAndObfuscatedHosts() {
        for text in ["https://xn--bcher-kva.invalid", "https://bücher.invalid"] {
            let result = Phishing.assess(text)
            XCTAssertTrue(result.indicators.contains(.international), text)
            XCTAssertNotEqual(result.level, .high)
        }
        for text in ["hxxps://example[.]invalid", "https://ex\u{200b}ample.invalid",
                     "https%3A%2F%2Fexample.invalid", "example。invalid"] {
            XCTAssertTrue(Phishing.assess(text).indicators.contains(.obfuscated), text)
        }
    }

    func testHighRiskCombinations() {
        let examples: [(String, PhishingIndicator)] = [
            ("PayPal: verify your account https://other.invalid", .brandMismatch),
            ("Enter your password https://apple.com.other.invalid", .misleadingHost),
            ("Send money immediately", .payment),
            ("Missed delivery. Pay a redelivery fee https://parcel.invalid", .delivery),
            ("Bank alert: card suspended. Verify your account https://other.invalid", .bank),
            ("IRS final notice. Pay your tax immediately", .government),
            ("You won the lottery! Claim your prize", .prize),
            ("Enter your PIN https://bank.invalid", .credentials),
            ("Your bank: reply with your code", .credentials)
        ]
        for (text, indicator) in examples {
            let risk = Phishing.assess(text)
            XCTAssertEqual(risk.level, .high, text)
            XCTAssertTrue(risk.indicators.contains(indicator), text)
            XCTAssertGreaterThanOrEqual(risk.indicators.count, 2, text)
            XCTAssertEqual(risk.recommendation, .junk, text)
            XCTAssertEqual(AppleMessagesAdapter.response(sender: "sender", body: text, policy: Policy()).action, .junk, text)
        }
    }

    func testOrdinaryMessagesAndWeakEvidence() {
        for text in ["Urgent, call me when you can", "Event tickets https://bit.ly/example",
                     "Meeting agenda https://unfamiliar.invalid", "https://xn--bcher-kva.invalid",
                     "Apple support article https://support.apple.com/help",
                     "Bank statement available in the app", "Your package was delivered today",
                     "Never share your OTP. Read https://example.invalid/security",
                     "Do not enter your password on public computers. https://example.invalid",
                     "Your verification code is 123456. Never share it.",
                     "Your appointment is confirmed for Tuesday", "The lottery results will air tonight"] {
            let result = Filter.check("sender", text, Policy())
            XCTAssertNotEqual(result.phishing?.level, .high, text)
            XCTAssertFalse(result.junk, text)
        }
        XCTAssertEqual(Phishing.assess("Urgent").level, .low)
        XCTAssertEqual(Phishing.assess("https://bit.ly/sample").recommendation, .review)
    }

    func testRulesAndTrustedOverridePreserveAssessment() {
        var policy = Policy()
        let sample = "Read https://tinyurl.com/demo"
        let threshold = Condition(field: .phishing, value: "50")
        policy.upsert(CustomRule(name: "Review", conditions: [threshold], action: .junk))
        let report = Filter.evaluate("sender", sample, policy)
        XCTAssertTrue(report.decision.junk)
        XCTAssertEqual(report.facts?.phishing, report.decision.phishing?.score)
        XCTAssertEqual(report.decision.phishing?.level, .medium)
        policy.add(.trust, "sender")
        let trusted = Filter.check("sender", "Verify your password https://example.invalid", policy)
        XCTAssertFalse(trusted.junk)
        XCTAssertEqual(trusted.phishing?.level, .high)
    }

    func testBoundedAndDeterministic() {
        let repeated = String(repeating: "https://bit.ly/example ", count: 80)
        let result = Phishing.assess(repeated)
        XCTAssertTrue(result.truncated)
        XCTAssertEqual(result.score, Phishing.assess("https://bit.ly/example").score)
        XCTAssertTrue(Phishing.assess(String(repeating: "a", count: 17000)).truncated)
        XCTAssertEqual(result.indicators, Phishing.assess(repeated).indicators)
    }
}
