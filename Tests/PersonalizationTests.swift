import XCTest
import IdentityLookup
@testable import ClearInbox

final class PersonalizationTests: XCTestCase {
    private let offer = "Save 20% off today. Shop now"

    func testDifferentPreferencesSameMessage() {
        var first = Policy()
        first.personalization.enabled = true
        first.personalization.choices[.retail] = .keep
        var second = first
        second.personalization.choices[.retail] = .filter
        let a = Filter.evaluate("Shop", offer, first)
        let b = Filter.evaluate("Shop", offer, second)
        XCTAssertEqual(a.reasonCodes, [.wanted])
        XCTAssertEqual(b.reasonCodes, [.unwanted])
        XCTAssertEqual(a.spamProbability, b.spamProbability)
        XCTAssertEqual(AppleMessagesAdapter.action(for: a.finalDecision), .allow)
        XCTAssertEqual(AppleMessagesAdapter.action(for: b.finalDecision), .junk)
        XCTAssertTrue(first.personalization.votes.isEmpty)
    }

    func testTopicsAndSafeguards() {
        let samples: [Topic: String] = [
            .retail: offer, .restaurant: "Pizza coupon", .newsletter: "Weekly newsletter",
            .political: "Vote for our candidate", .survey: "Complete our survey",
            .recruiting: "We are hiring", .financial: "Loan offer", .other: "Special offer"
        ]
        var policy = Policy(flagPromotions: true)
        policy.personalization.enabled = true
        for topic in Topic.allCases {
            policy.personalization.choices[topic] = .filter
            let report = Filter.evaluate("Store", samples[topic] ?? "", policy)
            XCTAssertEqual(report.facts.flatMap(Topic.detect), topic)
            XCTAssertEqual(report.decision.reason, .unwanted)
        }
        for alert in ["Your verification code is 123456", "Medical reminder", "Card alert",
                      "School closed today", "Your order has shipped"] {
            let decision = Filter.check("Store", alert + ". Shop now", policy)
            XCTAssertEqual(decision.reason, .important)
            XCTAssertFalse(decision.junk)
        }
        policy.personalization.allowed.insert("store")
        XCTAssertEqual(Filter.check("Store", offer, policy).reason, .personalSender)
        XCTAssertEqual(Filter.check("Store", "Your appointment is pending. Verify your password https://example.invalid", policy).reason, .phishing)
        policy.add(.block, "Store")
        XCTAssertEqual(Filter.check("Store", offer, policy).reason, .blockedSender)
    }

    func testBoundedFeedbackAndScope() {
        var profile = Personalization(enabled: true)
        func cutoff(_ sender: String, _ topic: Topic? = nil) -> Double {
            profile.cutoff(0.8, sender: sender, topic: topic)
        }
        for _ in 0..<5 { profile.vote(spam: true, sender: "news@EXAMPLE.invalid", topic: .newsletter) }
        XCTAssertEqual(cutoff("news@example.invalid"), 0.8)
        for _ in 0..<50 { profile.vote(spam: true, sender: "news@EXAMPLE.invalid", topic: .newsletter) }
        XCTAssertEqual(cutoff("other@example.invalid"), 0.76, accuracy: 0.0001)
        XCTAssertEqual(cutoff("other", .newsletter), 0.76, accuracy: 0.0001)
        XCTAssertEqual(cutoff("other@sub.example.invalid"), 0.79, accuracy: 0.0001)
        for _ in 0..<50 { profile.vote(spam: false, sender: "other@example.invalid", topic: nil) }
        XCTAssertEqual(cutoff("news@example.invalid"), 0.76, accuracy: 0.0001)
        XCTAssertEqual(cutoff("other@example.invalid"), 0.84, accuracy: 0.0001)
        let report = Filter.evaluate("news@example.invalid", "See you at lunch", Policy(personalization: profile))
        XCTAssertTrue(report.reasonCodes.contains(.adjustedThreshold))
        XCTAssertEqual(report.threshold, 0.76, accuracy: 0.0001)
    }

    func testPausePersistenceAndReset() throws {
        var policy = Policy()
        policy.add(.trust, "School")
        let original = policy
        policy.personalization.enabled = true
        policy.personalization.allowed.insert("store")
        policy.personalization.vote(spam: true, sender: "Store", topic: .retail)
        let data = try JSONEncoder().encode(policy)
        XCTAssertEqual(try JSONDecoder().decode(Policy.self, from: data), policy)
        policy.personalization.enabled = false
        let paused = policy
        policy.personalization.vote(spam: false, sender: "Store", topic: .retail)
        XCTAssertEqual(policy, paused)
        XCTAssertEqual(Filter.check("Store", offer, policy).codes, Filter.check("Store", offer, original).codes)
        policy.personalization = Personalization()
        XCTAssertEqual(policy, original)
    }
}
