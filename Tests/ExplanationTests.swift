import XCTest
@testable import ClearInbox

final class ExplanationTests: XCTestCase {
    func testTrustOverridesBothModelAndRules() {
        var policy = Policy()
        policy.add(.trust, "sender")
        policy.add(.phrase, "ringtone")
        policy.upsert(CustomRule(name: "Catch", conditions: [Condition(field: .keyword, value: "free")]))
        let report = Filter.evaluate("sender", "Free ringtone now", policy)
        XCTAssertEqual(report.predictedCategory, .junk)
        XCTAssertEqual(report.finalDecision, .legitimate)
        XCTAssertEqual(report.reasonCodes, [.trustedSender])
        XCTAssertEqual(report.listMatches, [.trust, .phrase])
        XCTAssertNil(report.decision.ruleID)
        XCTAssertNil(report.modelCutoff)
        XCTAssertEqual(report.matches.count, 1)
        XCTAssertTrue(report.decision.explanation.contains("trusted"))
    }

    func testBlockedAndSavedPhrase() {
        var policy = Policy()
        policy.add(.phrase, "coffee")
        policy.add(.block, "sender")
        XCTAssertEqual(Filter.evaluate("sender", "Coffee", policy).reasonCodes, [.blockedSender])
        XCTAssertEqual(Filter.evaluate("other", "Coffee", policy).reasonCodes, [.phrase])
        XCTAssertEqual(Filter.evaluate("sender", "Coffee", policy, model: nil).reasonCodes, [.blockedSender])
    }

    func testFirstMatchingConditionAndRuleWin() {
        let keyword = Condition(field: .keyword, value: "free")
        let probability = Condition(field: .spam, value: "70")
        var rule = CustomRule(name: "First", combination: .any, conditions: [keyword, probability], action: .protect)
        let other = CustomRule(name: "Later", conditions: [probability])
        let report = Filter.evaluate("", "Free ringtone now", Policy(custom: [rule, other]))
        XCTAssertEqual(report.decision.ruleID, rule.id)
        XCTAssertEqual(report.decision.conditionIDs, [keyword.id])
        XCTAssertEqual(report.reasonCodes, [.customRule])
        XCTAssertEqual(report.matches.count, 2)
        rule.combination = .all
        let all = Filter.evaluate("", "Free ringtone now", Policy(custom: [rule]))
        XCTAssertEqual(all.decision.conditionIDs, [keyword.id, probability.id])
        XCTAssertEqual(all.reasonCodes, [.customRule, .spamCondition])
        XCTAssertNil(all.record.modelCutoff)
    }

    func testCategoryRuleExplainsBalancedBaseline() {
        let rule = CustomRule(name: "Allow", conditions: [Condition(field: .category, value: MessageCategory.junk.rawValue)], action: .allow)
        let report = Filter.evaluate("", "Free ringtone now", Policy(custom: [rule], sensitivity: 0))
        XCTAssertEqual(report.reasonCodes, [.customRule, .categoryCondition, .modelSpam])
        XCTAssertEqual(report.finalDecision, .legitimate)
        XCTAssertEqual(report.record.modelCutoff, ModelDefaults.thresholds[1])
    }

    func testModelAndFallback() {
        let spam = Filter.evaluate("", "Free ringtone now", Policy())
        XCTAssertEqual(spam.reasonCodes, [.modelSpam])
        XCTAssertEqual(spam.decision.reason.source, .model)
        let uncertain = Filter.evaluate("", "Reference 123", Policy())
        XCTAssertEqual(uncertain.reasonCodes, [.uncertain, .modelBelowThreshold])
        let missing = Filter.evaluate("", "Reference 123", Policy(), model: nil)
        XCTAssertEqual(missing.reasonCodes, [.inferenceUnavailable])
        XCTAssertNil(missing.record.spamProbability)
        XCTAssertNil(missing.record.modelVersion)
        XCTAssertEqual(Filter.evaluate("", " ", Policy()).reasonCodes, [.missingBody])
    }

    func testRiskAssessmentAndPreferenceAreDistinct() {
        let text = "Verify your password https://apple.com.other.invalid"
        let risk = Filter.evaluate("", text, Policy())
        XCTAssertEqual(risk.reasonCodes, [.phishing])
        XCTAssertTrue(risk.record.observedIndicators.contains(.misleadingHost))
        let rule = CustomRule(name: "Sort", conditions: [Condition(field: .phishing, value: "75")], action: .promotion)
        let override = Filter.evaluate("", text, Policy(custom: [rule]))
        XCTAssertEqual(override.reasonCodes, [.customRule, .riskCondition])
        XCTAssertEqual(override.finalDecision, .promotion)
        XCTAssertTrue(override.decision.recommendation.contains("Verify"))
        let promotion = Filter.evaluate("", "Shop now", Policy(flagPromotions: true))
        XCTAssertEqual(promotion.reasonCodes, [.promotionPreference])
        XCTAssertEqual(promotion.decision.reason.source, .preference)
        XCTAssertEqual(Filter.evaluate("", "Your verification code is 123456", Policy()).reasonCodes, [.verificationCode])
    }

    func testIncomingFailureReasons() {
        enum Failure: Error { case unavailable }
        XCTAssertEqual(AppleMessagesAdapter.incoming(sender: nil, body: "hello", policy: Policy()).codes, [.missingSender])
        XCTAssertEqual(AppleMessagesAdapter.incoming(sender: "abc", body: nil, policy: Policy()).codes, [.missingBody])
        let failed = AppleMessagesAdapter.incoming(sender: "abc", body: "hello", policy: Policy()) { _, _, _ in
            throw Failure.unavailable
        }
        XCTAssertEqual(failed.codes, [.classificationFailed])
        XCTAssertEqual(failed.category, .uncertain)
    }

    func testRecordExcludesFreeText() throws {
        let rule = CustomRule(name: "private-rule", conditions: [Condition(field: .phrase, value: "private-text")])
        let report = Filter.evaluate("private-sender", "private-text https://private.invalid", Policy(custom: [rule]))
        let data = try JSONEncoder().encode(report.record)
        XCTAssertFalse(String(decoding: data, as: UTF8.self).contains("private"))
        XCTAssertEqual(try JSONDecoder().decode(DecisionRecord.self, from: data), report.record)
    }

    func testFeatureEffectsReconstructPrediction() throws {
        for text in ["Free ringtone now", "See you at lunch", "Read https://example.invalid", String(repeating: "abc123 ", count: 400)] {
            let probability = try XCTUnwrap(SpamModel.predict(text)).probability
            let measured = try XCTUnwrap(FeatureEffects.measure(text, expected: probability))
            XCTAssertEqual(measured.reconstructed, probability, accuracy: 0.000001)
            XCTAssertEqual(measured.effects.contains { $0.id == .url }, text.contains("https://"))
            XCTAssertFalse(measured.effects.isEmpty)
        }
        XCTAssertNil(FeatureEffects.measure("Free ringtone now", expected: 0))
    }
}
