import XCTest
import IdentityLookup
@testable import ClearInbox

final class RuleEngineTests: XCTestCase {
    private func rule(_ field: Field, _ value: String, _ action: RuleAction = .junk) -> CustomRule {
        CustomRule(name: field.rawValue, conditions: [Condition(field: field, value: value)], action: action)
    }

    func testPhoneExactAndSenderPrecedence() {
        var policy = Policy()
        policy.upsert(rule(.phone, "+1 (202) 555-0123"))
        XCTAssertTrue(Filter.check("+12025550123", "hi", policy).junk)
        XCTAssertFalse(Filter.check("2025550123", "hi", policy).junk)
        policy.add(.trust, "+1-202-555-0123")
        XCTAssertFalse(Filter.check("+12025550123", "hi", policy).junk)
        policy.add(.block, "+12025550123")
        XCTAssertEqual(policy.rules.count, 1)
        policy.ordered[0].action = .protect
        XCTAssertTrue(Filter.check("+12025550123", "hi", policy).junk)
        policy.rules.append(Rule(kind: .trust, value: "+12025550123"))
        XCTAssertFalse(Filter.check("+12025550123", "hi", policy).junk)
    }

    func testDomainAndMailboxBoundaries() {
        var policy = Policy()
        policy.upsert(rule(.domain, "EXAMPLE.invalid."))
        XCTAssertTrue(Filter.check("Name@Example.invalid", "hi", policy).junk)
        for sender in ["example.invalid", "a@sub.example.invalid", "a@badexample.invalid", "a@@example.invalid"] {
            XCTAssertFalse(Filter.check(sender, "hi", policy).junk)
        }
        policy.ordered = [rule(.email, "Name+tag@example.invalid")]
        XCTAssertTrue(Filter.check("Name+tag@EXAMPLE.invalid", "hi", policy).junk)
        XCTAssertFalse(Filter.check("name+tag@example.invalid", "hi", policy).junk)
        XCTAssertFalse(Filter.check("Name@example.invalid", "hi", policy).junk)
    }

    func testUnicodeAndCombinations() {
        var policy = Policy()
        var both = rule(.keyword, "CAFÉ")
        both.conditions.append(Condition(field: .phrase, value: "book now"))
        policy.upsert(both)
        XCTAssertTrue(Filter.check("", "cafe\u{301}! BOOK\n now", policy).junk)
        XCTAssertFalse(Filter.check("", "caféteria book now", policy).junk)
        both.combination = .any
        policy.upsert(both)
        XCTAssertEqual(policy.ordered.count, 1)
        XCTAssertTrue(Filter.check("", "book now", policy).junk)
        XCTAssertTrue(Filter.check("", "Café?", policy).junk)
        XCTAssertFalse(Filter.check("", "caféteria", policy).junk)
    }

    func testLiteralPhrases() {
        var policy = Policy()
        policy.upsert(rule(.phrase, "(a+)+$"))
        XCTAssertFalse(Filter.check("", String(repeating: "a", count: 4000), policy).junk)
        XCTAssertTrue(Filter.check("", "(a+)+$", policy).junk)
    }

    func testSuspiciousLinks() {
        var policy = Policy()
        policy.upsert(rule(.url, ""))
        for text in ["http://example.invalid", "https://example.invalid@other.invalid", "https://192.0.2.1", "https://bit.ly/sample"] {
            XCTAssertTrue(Filter.check("", text, policy).junk)
        }
        XCTAssertFalse(Filter.check("", "https://example.invalid", policy).junk)
    }

    func testThresholdsAreInclusive() throws {
        let text = "Urgent verify your account https://example.invalid"
        let facts = try XCTUnwrap(Filter.evaluate("", text, Policy()).facts)
        let estimate = try XCTUnwrap(facts.spam)
        XCTAssertGreaterThan(estimate, 0)
        XCTAssertEqual(facts.phishing, 95)
        for (field, limit) in [(Field.spam, estimate), (.phishing, facts.phishing)] {
            XCTAssertTrue(Condition(field: field, value: String(limit)).matches(facts))
            XCTAssertFalse(Condition(field: field, value: String(limit + 1)).matches(facts))
        }
    }

    func testCategoryBeforePreferencesAndListPriority() {
        var policy = Policy(sensitivity: 2)
        policy.upsert(rule(.category, MessageCategory.promotion.rawValue, .transaction))
        XCTAssertEqual(Filter.check("sender", "Shop now", policy).category, .transaction)
        policy.add(.trust, "sender")
        XCTAssertEqual(Filter.check("sender", "Shop now", policy).category, .legitimate)
        policy.ordered[0].enabled = false
        XCTAssertTrue(Filter.check("other", "Shop now", policy).junk)
    }

    func testReorderingAndPreview() {
        var policy = Policy()
        let first = rule(.keyword, "coffee", .protect)
        let second = rule(.phrase, "coffee bean")
        policy.ordered = [first, second]
        XCTAssertTrue(first.warnings(in: policy).contains { $0.contains(second.name) })
        let report = Filter.evaluate("sender", "coffee bean", policy)
        XCTAssertEqual(report.matches, [first, second])
        XCTAssertEqual(report.decision.category, .legitimate)
        policy.ordered.swapAt(0, 1)
        XCTAssertTrue(Filter.check("sender", "coffee bean", policy).junk)
        policy.ordered.removeFirst()
        XCTAssertFalse(Filter.check("sender", "coffee bean", policy).junk)
    }

    func testWarnings() {
        var policy = Policy()
        policy.upsert(rule(.phone, "12345"))
        let disjoint = rule(.phone, "54321", .allow)
        XCTAssertTrue(disjoint.warnings(in: policy).isEmpty)
        XCTAssertFalse(rule(.phrase, "a").warnings(in: policy).isEmpty)
        var impossible = disjoint
        impossible.conditions.append(Condition(field: .domain, value: "example.invalid"))
        XCTAssertFalse(impossible.warnings(in: policy).isEmpty)
        policy.add(.block, "54321")
        XCTAssertFalse(disjoint.warnings(in: policy).isEmpty)
    }

    func testRejectInvalidConditionsEvenInOR() {
        for (field, value) in [(Field.phone, "12abc"), (.email, "@invalid"), (.domain, "a..invalid"),
                               (.keyword, "two words"), (.phrase, "  "), (.url, "no"), (.category, "unknown"),
                               (.spam, "NaN"), (.spam, "101"), (.phishing, "-1"), (.phishing, "0")] {
            var invalid = rule(field, value)
            invalid.combination = .any
            invalid.conditions.append(Condition(field: .phrase, value: "hello"))
            XCTAssertFalse(invalid.valid)
            XCTAssertFalse(Filter.check("sender", "hello", Policy(custom: [invalid])).junk)
        }
        XCTAssertFalse(CustomRule(name: "Empty", conditions: []).valid)
    }

    func testPersistenceAndMalformedSnapshot() throws {
        let file = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: file) }
        var policy = Policy()
        policy.add(.trust, "store")
        policy.ordered = [rule(.keyword, "sale"), rule(.phrase, "deadline", .promotion)]
        policy.ordered[0].enabled = false
        try policy.publish(to: file)
        XCTAssertEqual(Policy.read(from: file), policy)
        let saved = try Data(contentsOf: file)
        _ = AppleMessagesAdapter.response(sender: "other", body: "deadline", policy: Policy.read(from: file))
        XCTAssertEqual(try Data(contentsOf: file), saved)
        policy.ordered.append(rule(.spam, "150"))
        try policy.publish(to: file)
        XCTAssertEqual(Policy.read(from: file).ordered.count, 2)
        try Data("broken".utf8).write(to: file)
        XCTAssertEqual(Policy.read(from: file), Policy())
    }

    func testUnknownConditionDoesNotEraseOtherRules() throws {
        var policy = Policy()
        policy.add(.trust, "store")
        policy.ordered = [rule(.keyword, "sale"), rule(.phrase, "deadline", .promotion)]
        let json = String(decoding: try JSONEncoder().encode(policy), as: UTF8.self)
        let edited = json.replacingOccurrences(of: "Keyword", with: "Unknown field")
        let restored = try JSONDecoder().decode(Policy.self, from: Data(edited.utf8))
        XCTAssertEqual(restored.rules, policy.rules)
        XCTAssertEqual(restored.ordered, [policy.ordered[1]])
    }

    func testSupportedActionsAndPlatformGuard() {
        for action in RuleAction.allCases {
            let policy = Policy(custom: [rule(.keyword, "hello", action)])
            XCTAssertEqual(AppleMessagesAdapter.response(sender: "sender", body: "hello", policy: policy).action,
                           AppleMessagesAdapter.action(for: action.category))
            XCTAssertEqual(AppleMessagesAdapter.response(sender: nil, body: "hello", policy: policy).action, .allow)
        }
    }
}
