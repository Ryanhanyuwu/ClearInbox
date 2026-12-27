import XCTest
@testable import ClearInbox

final class FilterTests: XCTestCase {
    func testModelAndThresholds() {
        XCTAssertNotNil(Filter.model)
        let text = "Urgent https://example.invalid"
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
