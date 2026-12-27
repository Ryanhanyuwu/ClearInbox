import XCTest
@testable import ClearInbox

final class ModelTests: XCTestCase {
    struct Fixture: Decodable {
        let text: String
        let indices: [Int]
        let probability: Double?
    }

    func testPythonParity() throws {
        let url = try XCTUnwrap(Bundle(for: ModelTests.self).url(forResource: "Parity", withExtension: "json"))
        let cases = try JSONDecoder().decode([Fixture].self, from: Data(contentsOf: url))
        XCTAssertGreaterThanOrEqual(cases.count, 8)
        for sample in cases {
            XCTAssertEqual(SMSFeatures.indices(sample.text), sample.indices)
            let prediction = SpamModel.predict(sample.text)
            if let expected = sample.probability {
                XCTAssertEqual(try XCTUnwrap(prediction).probability, expected, accuracy: 1e-6)
            } else { XCTAssertNil(prediction) }
        }
    }

    func testFailureAndMissingFeatures() {
        let spamRule = CustomRule(name: "Threshold", conditions: [Condition(field: .spam, value: "1")])
        let report = ClassificationEngine.evaluate("sender", "Free ringtone now", Policy(custom: [spamRule]), model: nil)
        XCTAssertNil(report.spamProbability)
        XCTAssertNil(report.confidence)
        XCTAssertTrue(report.reasonCodes.contains(.inferenceUnavailable))
        XCTAssertEqual(report.finalDecision, .uncertain)
        XCTAssertEqual(ClassificationEngine.evaluate("sender", "Enter your password https://example.invalid",
                                                      Policy(), model: nil).finalDecision, .junk)
        XCTAssertNil(SpamModel.predict("你好"))
    }

    func testSensitivityAndOverrides() throws {
        let sample = "Free cash call today"
        var policy = Policy()
        XCTAssertFalse(Filter.check("store", sample, policy).junk)
        policy.sensitivity = 2
        XCTAssertTrue(Filter.check("store", sample, policy).junk)
        policy.customThresholds = [0.99, 0.90, 0.70]
        XCTAssertFalse(Filter.check("store", sample, policy).junk)
        policy.add(.trust, "store")
        let report = ClassificationEngine.evaluate("store", "Free ringtone now", policy)
        XCTAssertEqual(report.predictedCategory, .junk)
        XCTAssertEqual(report.finalDecision, .legitimate)
        XCTAssertEqual(report.modelVersion, "uci-sms-v1")
        XCTAssertTrue(report.reasonCodes.contains(.trustedSender))
        XCTAssertGreaterThan(try XCTUnwrap(report.confidence), 0.80)
    }

    func testThresholdValidation() throws {
        XCTAssertTrue(Policy.validThresholds(ModelDefaults.thresholds))
        for values in [[0.99], [1.2, 0.8, 0.6], [0.9, 0.8, 0.4], [0.8, 0.8, 0.6], [0.6, 0.7, 0.8], [Double.nan, 0.8, 0.6]] {
            XCTAssertFalse(Policy.validThresholds(values))
            XCTAssertEqual(Policy(customThresholds: values).thresholds, ModelDefaults.thresholds)
        }
        let policy = Policy(customThresholds: [0.98, 0.88, 0.58])
        XCTAssertEqual(try JSONDecoder().decode(Policy.self, from: JSONEncoder().encode(policy)), policy)
        let limit = String(repeating: "a", count: 2048)
        XCTAssertEqual(SMSFeatures.indices(limit), SMSFeatures.indices(limit + " extra"))
    }
}
