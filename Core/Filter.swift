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
    var personalization = Personalization()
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
        personalization = (try? data.decode(Personalization.self, forKey: .personalization)) ?? Personalization()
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

enum MessageCategory: String, Codable, CaseIterable {
    case legitimate = "Legitimate"
    case junk = "Likely junk"
    case promotion = "Promotion"
    case transaction = "Transaction"
    case uncertain = "Uncertain"
}

typealias Filter = ClassificationEngine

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
        var reasonCodes: [ReasonCode] { decision.codes }
        var listMatches: [Kind] = []
        var threshold = ModelDefaults.thresholds[1]
    }

    static func evaluate(_ sender: String, _ body: String, _ policy: Policy,
                         model: MLModel? = SpamModel.bundled) -> Report {
        let id = Normalize.sender(sender)
        let text = Normalize.text(body)
        guard !text.isEmpty else {
            return Report(decision: Decision(category: .uncertain, reason: .missingBody), threshold: policy.cutoff)
        }
        let prediction = SpamModel.predict(body, model: model)
        let assessment = Phishing.assess(text)
        let signals = extract(text, assessment)
        // Category conditions see the unmodified baseline, never another rule's output.
        let baseline = classify(text, signals, assessment, prediction, cutoff: ModelDefaults.thresholds[1])
        let facts = Facts(sender: id, text: text, category: baseline.category, prediction: prediction, assessment: assessment)
        var matches = [CustomRule]()
        var used = [Condition]()
        for rule in policy.ordered {
            guard let conditions = rule.matchingConditions(facts) else { continue }
            if matches.isEmpty { used = conditions }
            matches.append(rule)
        }
        let listed = policy.rules.filter {
            !$0.value.isEmpty && $0.kind != .phrase && !id.isEmpty && Normalize.sender($0.value) == id
        }
        let phrase = policy.rules.contains {
            guard $0.kind == .phrase else { return false }
            let value = Normalize.text($0.value)
            return !value.isEmpty && text.contains(value)
        }
        var lists = Kind.allCases.filter { kind in listed.contains { $0.kind == kind } }
        if phrase { lists.append(.phrase) }

        var cutoff = policy.cutoff
        func result(_ choice: Decision) -> Report {
            var decision = choice
            decision.phishing = assessment
            decision.prediction = prediction
            return Report(decision: decision, matches: matches, facts: facts,
                          listMatches: lists, threshold: cutoff)
        }
        if lists.contains(.trust) { return result(Decision(category: .legitimate, reason: .trustedSender)) }
        if lists.contains(.block) { return result(Decision(category: .junk, reason: .blockedSender)) }
        if let winner = matches.first {
            var codes = [ReasonCode]()
            for condition in used {
                switch condition.field {
                case .spam: codes.append(.spamCondition)
                case .phishing: codes.append(.riskCondition)
                case .url: codes.append(.urlCondition)
                case .category: codes += [.categoryCondition] + baseline.codes
                default: break
                }
            }
            var seen = Set<ReasonCode>()
            return result(Decision(category: winner.action.category, reason: .customRule,
                                   ruleID: winner.id, conditionIDs: used.map(\.id),
                                   supporting: codes.filter { seen.insert($0).inserted }))
        }
        if phrase { return result(Decision(category: .junk, reason: .phrase)) }
        if assessment.recommendation == .junk { return result(baseline) }
        if Topic.important(facts) {
            if baseline.category == .transaction { return result(baseline) }
            return result(Decision(category: .uncertain, reason: .important))
        }
        let profile = policy.personalization
        if profile.enabled {
            let topic = Topic.detect(facts)
            if !id.isEmpty && profile.allowed.contains(id) {
                return result(Decision(category: .uncertain, reason: .personalSender))
            }
            if let topic {
                switch profile.choices[topic] ?? .automatic {
                case .keep: return result(Decision(category: .uncertain, reason: .wanted))
                case .filter: return result(Decision(category: .junk, reason: .unwanted))
                case .automatic: break
                }
            }
            cutoff = profile.cutoff(policy.cutoff, sender: id, topic: topic)
        }
        if (policy.flagPromotions ?? (policy.sensitivity == 2)) && signals.inputs["promotion"] == 1 {
            return result(Decision(category: .junk, reason: .promotionPreference))
        }
        var decision = cutoff == ModelDefaults.thresholds[1] ? baseline : classify(text, signals, assessment, prediction, cutoff: cutoff)
        if cutoff != policy.cutoff && (decision.codes.contains(.modelSpam) || decision.codes.contains(.modelBelowThreshold)) {
            decision.supporting.append(.adjustedThreshold)
        }
        return result(decision)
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
        func contains(_ words: [String]) -> Bool {
            words.contains { text.contains($0) }
        }
        if assessment.recommendation == .junk {
            return Decision(category: .junk, reason: .phishing)
        }
        if !link && !offer && !reward {
            let code = contains(["verification code", "security code", "one-time code", "one time password", " otp ", "otp:", "otp is", "login code"])
                && text.range(of: #"(?:^|[^0-9])[0-9]{4,8}(?:[^0-9]|$)"#, options: .regularExpression) != nil
            if code { return Decision(category: .transaction, reason: .verificationCode) }
            if contains(["appointment reminder", "your appointment", "appointment confirmed", "your order has shipped", "payment received"]) {
                return Decision(category: .transaction, reason: .transaction)
            }
        }
        guard let prediction else { return Decision(category: .uncertain, reason: .inferenceUnavailable) }
        if prediction.probability >= cutoff { return Decision(category: .junk, reason: .modelSpam) }
        if offer { return Decision(category: .promotion, reason: .promotion, supporting: [.modelBelowThreshold]) }
        if reasons.isEmpty && contains(["see you", "lunch", "on my way", "are you free", "dinner", "how are you"]) {
            return Decision(category: .legitimate, reason: .personal, supporting: [.modelBelowThreshold])
        }
        return Decision(category: .uncertain, reason: .uncertain, supporting: [.modelBelowThreshold])
    }
}
