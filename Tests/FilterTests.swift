import XCTest
@testable import ClearInbox

final class FilterTests: XCTestCase {
    func testModelAndThresholds() {
        XCTAssertNotNil(SpamModel.bundled)
        let text = "Free ringtone now"
        XCTAssertFalse(Filter.check("", "Urgent https://example.invalid", Policy()).junk)
        XCTAssertTrue(Filter.check("", text, Policy()).junk)
        XCTAssertFalse(Filter.check("", text, Policy(sensitivity: 0)).junk)
        XCTAssertFalse(Filter.check("", "Lunch tomorrow?", Policy()).junk)
        XCTAssertTrue(Filter.check("", "Shop now", Policy(sensitivity: 2)).junk)
    }

    func testOverrideAndRemoval() throws {
        var policy = Policy()
        let text = "Verify your password https://example.invalid"
        XCTAssertTrue(Filter.check("", text, policy).junk)
        policy.add(.phrase, "VERIFY")
        policy.add(.block, " Store ")
        policy.add(.trust, "STORE")
        XCTAssertEqual(policy.rules.count, 2)
        XCTAssertFalse(Filter.check("store", text, policy).junk)
        XCTAssertTrue(Filter.check("other", "Verify", policy).junk)
        policy.add(.block, "store")
        XCTAssertTrue(Filter.check("store", "Hello", policy).junk)
        policy.rules.removeAll()
        policy.add(.phrase, " ")
        XCTAssertFalse(Filter.check("store", "Hello", policy).junk)
        let data = try JSONEncoder().encode(policy)
        XCTAssertEqual(try JSONDecoder().decode(Policy.self, from: data).rules, [])
    }
}

final class CategoryTests: XCTestCase {
    func testExistingPolicyKeepsStrictPromotionBehavior() throws {
        let legacy = Data(#"{"rules":[],"sensitivity":2}"#.utf8)
        var policy = try JSONDecoder().decode(Policy.self, from: legacy)
        XCTAssertNil(policy.flagPromotions)
        XCTAssertTrue(Filter.check("", "Shop now", policy).junk)
        policy.flagPromotions = false
        XCTAssertFalse(Filter.check("", "Shop now", policy).junk)
        XCTAssertTrue(Filter.check("", "Sign in https://example.invalid", policy).junk)
    }

    func testPromotionOverrideRespectsTrustedSenders() throws {
        var policy = Policy()
        policy.flagPromotions = true
        policy.add(.trust, "store")
        let restored = try JSONDecoder().decode(Policy.self, from: JSONEncoder().encode(policy))
        XCTAssertEqual(restored, policy)
        XCTAssertTrue(Filter.check("", "Shop now", restored).junk)
        XCTAssertFalse(Filter.check("store", "Shop now", restored).junk)
    }
}
