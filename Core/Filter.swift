import Foundation
import CoreML

enum Kind: String, Codable, CaseIterable {
    case trust = "Trust sender", block = "Block sender", phrase = "Flag phrase"
}

struct Rule: Codable, Hashable {
    let kind: Kind
    let value: String
}

struct Policy: Codable, Equatable {
    // Missing in older policies. Follow the existing sensitivity behavior by default.
    var flagPromotions: Bool?
    var customThresholds: [Double]?
    static func validThresholds(_ values: [Double]) -> Bool {
        values.count == 3 && values.allSatisfy { $0.isFinite && (0.5...1.0).contains($0) }
            && values[0] > values[1] && values[1] > values[2]
    }
    var thresholds: [Double] {
        if let values = customThresholds, Self.validThresholds(values) { return values }
        return ModelDefaults.thresholds
    }
    var cutoff: Double { thresholds[(0...2).contains(sensitivity) ? sensitivity : 1] }
    var sensitivityName: String {
        sensitivity == 0 ? "Conservative" : sensitivity == 2 ? "Aggressive" : "Balanced"
    }
    var custom: [CustomRule]?
    var rules: [Rule] = []
    var sensitivity = 1
    static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.org.example.ClearInbox")?
            .appendingPathComponent("policy.json")
    }

    static func read(from url: URL? = Policy.file) -> Policy {
        guard let url, let data = try? Data(contentsOf: url),
              let policy = try? JSONDecoder().decode(Self.self, from: data) else { return Policy() }
        return policy
    }

}

extension Policy {
    // Decode each custom rule independently. An unknown field must never turn
    // an AND group into a less restrictive rule or discard unrelated protections.
    private struct StoredRule: Decodable {
        let rule: CustomRule?
        init(from decoder: Decoder) throws {
            rule = try? CustomRule(from: decoder)
        }
    }

    init(from decoder: Decoder) throws {
        let data = try decoder.container(keyedBy: CodingKeys.self)
        rules = try data.decode([Rule].self, forKey: .rules)
        let level = try data.decode(Int.self, forKey: .sensitivity)
        sensitivity = (0...2).contains(level) ? level : 1
        if let values = try? data.decode([Double].self, forKey: .customThresholds), Self.validThresholds(values) {
            customThresholds = values
        }
        flagPromotions = try data.decodeIfPresent(Bool.self, forKey: .flagPromotions)
        if let entries = try data.decodeIfPresent([StoredRule].self, forKey: .custom) {
            var ids = Set<UUID>()
            custom = entries.prefix(100).compactMap { entry in
                guard let rule = entry.rule, rule.valid, ids.insert(rule.id).inserted else { return nil }
                return rule
            }
        }
    }
}

enum MessageCategory: String, CaseIterable {
    case legitimate = "Legitimate"
    case junk = "Likely junk"
    case promotion = "Promotion"
    case transaction = "Transaction"
    case uncertain = "Uncertain"
}

struct Decision {
    let category: MessageCategory
    var junk: Bool { category == .junk }
    let explanation: String
    var phishing: PhishingAssessment?
    var reason: ReasonCode = .uncertain
    var prediction: SpamPrediction?
}

typealias Filter = ClassificationEngine

enum ReasonCode: String {
    case missingBody, trustedSender, blockedSender, customRule, phrase, promotionPreference
    case phishing, transaction, modelSpam, modelBelowThreshold, inferenceUnavailable, promotion, personal, uncertain
}

enum ClassificationEngine {
    static func check(_ sender: String, _ body: String, _ policy: Policy) -> Decision {
        evaluate(sender, body, policy).decision
    }

    struct Report {
        let decision: Decision
        var matches: [CustomRule] = []
        var facts: Facts?
        var predictedCategory: MessageCategory { decision.prediction?.predicted ?? .uncertain }
        var spamProbability: Double? { decision.prediction?.probability }
        var confidence: Double? { decision.prediction?.confidence }
        var modelVersion: String { ModelDefaults.version }
        var finalDecision: MessageCategory { decision.category }
        var reasonCodes: [ReasonCode] {
            guard let probability = spamProbability else {
                return decision.reason == .inferenceUnavailable ? [.inferenceUnavailable] : [decision.reason, .inferenceUnavailable]
            }
            let outcome: ReasonCode = probability >= threshold ? .modelSpam : .modelBelowThreshold
            return decision.reason == outcome ? [outcome] : [decision.reason, outcome]
        }
        var threshold = ModelDefaults.thresholds[1]
    }

    static func evaluate(_ sender: String, _ body: String, _ policy: Policy,
                         model: MLModel? = SpamModel.bundled) -> Report {
        let id = Normalize.sender(sender)
        let text = Normalize.text(body)
        guard !text.isEmpty else {
            return Report(decision: Decision(category: .uncertain, explanation: "No message text available.", reason: .missingBody), threshold: policy.cutoff)
        }
        let prediction = SpamModel.predict(body, model: model)
        let assessment = Phishing.assess(text)
        let signals = extract(text, assessment)
        // Category conditions see the unmodified baseline, never another rule's output.
        let baseline = classify(text, signals, assessment, prediction, cutoff: ModelDefaults.thresholds[1])
        let facts = Facts(sender: id, text: text, category: baseline.category, prediction: prediction, assessment: assessment)
        let matches = policy.ordered.filter { $0.matches(facts) }
        func result(_ category: MessageCategory, _ why: String, _ reason: ReasonCode) -> Report {
            Report(decision: Decision(category: category, explanation: why, phishing: assessment,
                                      reason: reason, prediction: prediction),
                   matches: matches, facts: facts, threshold: policy.cutoff)
        }
        if !id.isEmpty {
            let listed = policy.rules.filter { $0.kind != .phrase && Normalize.sender($0.value) == id }
            if listed.contains(where: { $0.kind == .trust }) { return result(.legitimate, "Trusted sender", .trustedSender) }
            if listed.contains(where: { $0.kind == .block }) { return result(.junk, "Blocked sender", .blockedSender) }
        }
        if let winner = matches.first {
            return result(winner.action.category, winner.name + " • " + winner.action.rawValue, .customRule)
        }
        if policy.rules.contains(where: {
            guard $0.kind == .phrase else { return false }
            let phrase = Normalize.text($0.value)
            return !phrase.isEmpty && text.contains(phrase)
        }) { return result(.junk, "Matched a phrase you flagged.", .phrase) }
        if (policy.flagPromotions ?? (policy.sensitivity == 2)) && signals.inputs["promotion"] == 1 {
            return result(.junk, "Promotion rule", .promotionPreference)
        }
        let decision = policy.cutoff == ModelDefaults.thresholds[1] ? baseline : classify(text, signals, assessment, prediction, cutoff: policy.cutoff)
        return result(decision.category, decision.explanation, decision.reason)
    }

    private typealias Signals = (inputs: [String: Double], reasons: [String])

    private static func extract(_ text: String, _ assessment: PhishingAssessment) -> Signals {
        let promotions = ["% off", "sale ends", "shop now", "discount", "promo code", "limited time offer"]
        let flags = assessment.indicators
        let signals = [
            ("link", "Web link", assessment.hasLink),
            ("urgent", "Urgency", flags.contains(.urgent)),
            ("credentials", "Account access", flags.contains(.credentials)),
            ("prize", "Reward offer", flags.contains(.prize)),
            ("promotion", "Promotion", promotions.contains { text.contains($0) })
        ]
        var inputs = [String: Double]()
        var reasons = [String]()
        for (key, reason, found) in signals {
            inputs[key] = found ? 1 : 0
            if found { reasons.append(reason) }
        }
        return (inputs, reasons)
    }

    private static func classify(_ text: String, _ signals: Signals, _ assessment: PhishingAssessment, _ prediction: SpamPrediction?, cutoff: Double) -> Decision {
        let (inputs, reasons) = signals
        let link = inputs["link"] == 1
        let reward = inputs["prize"] == 1
        let offer = inputs["promotion"] == 1
        let evidence = reasons.joined(separator: " · ")
        func contains(_ words: [String]) -> Bool {
            words.contains { text.contains($0) }
        }
        if assessment.recommendation == .junk {
            return Decision(category: .junk, explanation: "Multiple phishing indicators. Verify independently.", reason: .phishing)
        }
        if !link && !offer && !reward {
            let code = contains(["verification code", "security code", "one-time code", "one time password", " otp ", "otp:", "otp is", "login code"])
                && text.range(of: #"(?:^|[^0-9])[0-9]{4,8}(?:[^0-9]|$)"#, options: .regularExpression) != nil
            if code || contains(["appointment reminder", "your appointment", "appointment confirmed", "your order has shipped", "payment received"]) {
                return Decision(category: .transaction, explanation: code ? "Verification code" : "Appointment, payment or order update", reason: .transaction)
            }
        }

        if let prediction, prediction.probability >= cutoff {
            return Decision(category: .junk, explanation: "Spam estimate reached your filtering threshold.", reason: .modelSpam)
        }
        guard prediction != nil else {
            return Decision(category: .uncertain, explanation: "No spam estimate. Conservative rules only.", reason: .inferenceUnavailable)
        }
        if offer { return Decision(category: .promotion, explanation: evidence, reason: .promotion) }
        if reasons.isEmpty && contains(["see you", "lunch", "on my way", "are you free", "dinner", "how are you"]) {
            return Decision(category: .legitimate, explanation: "Conversational wording with no recognized warnings.", reason: .personal)
        }
        return Decision(category: .uncertain, explanation: reasons.isEmpty ?
            "No clear match. Normal delivery." : "Insufficient evidence • " + evidence)
    }
}
