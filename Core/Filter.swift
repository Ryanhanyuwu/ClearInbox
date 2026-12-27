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
    var sensitivityName: String {
        sensitivity == 0 ? "Gentle" : sensitivity == 2 ? "Strict" : "Balanced"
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
}

enum Filter {
    static let model: MLModel? = {
        guard let url = Bundle.main.url(forResource: "Risk", withExtension: "mlmodelc") else { return nil }
        return try? MLModel(contentsOf: url)
    }()

    static func check(_ sender: String, _ body: String, _ policy: Policy) -> Decision {
        evaluate(sender, body, policy).decision
    }

    struct Report {
        let decision: Decision
        var matches: [CustomRule] = []
        var facts: Facts?
    }

    static func evaluate(_ sender: String, _ body: String, _ policy: Policy) -> Report {
        let id = Normalize.sender(sender)
        let text = Normalize.text(body)
        guard !text.isEmpty else {
            return Report(decision: Decision(category: .uncertain, explanation: "No message text available."))
        }
        let assessment = Phishing.assess(text)
        let signals = extract(text, assessment)
        // Category conditions see the unmodified baseline, never another rule's output.
        let baseline = classify(text, signals, assessment, sensitivity: 1)
        let facts = Facts(sender: id, text: text, category: baseline.category, signals: signals.inputs, assessment: assessment)
        let matches = policy.ordered.filter { $0.matches(facts) }
        func result(_ category: MessageCategory, _ why: String) -> Report {
            Report(decision: Decision(category: category, explanation: why, phishing: assessment), matches: matches, facts: facts)
        }
        if !id.isEmpty {
            let listed = policy.rules.filter { $0.kind != .phrase && Normalize.sender($0.value) == id }
            if listed.contains(where: { $0.kind == .trust }) { return result(.legitimate, "Trusted sender") }
            if listed.contains(where: { $0.kind == .block }) { return result(.junk, "Blocked sender") }
        }
        if let winner = matches.first {
            return result(winner.action.category, winner.name + " • " + winner.action.rawValue)
        }
        if policy.rules.contains(where: {
            guard $0.kind == .phrase else { return false }
            let phrase = Normalize.text($0.value)
            return !phrase.isEmpty && text.contains(phrase)
        }) { return result(.junk, "Matched a phrase you flagged.") }
        if (policy.flagPromotions ?? (policy.sensitivity == 2)) && signals.inputs["promotion"] == 1 {
            return result(.junk, "Promotion rule")
        }
        let decision = policy.sensitivity == 1 ? baseline : classify(text, signals, assessment, sensitivity: policy.sensitivity)
        return result(decision.category, decision.explanation)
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

    private static func classify(_ text: String, _ signals: Signals, _ assessment: PhishingAssessment, sensitivity: Int) -> Decision {
        let (inputs, reasons) = signals
        let link = inputs["link"] == 1
        let reward = inputs["prize"] == 1
        let urgent = inputs["urgent"] == 1
        let offer = inputs["promotion"] == 1
        let evidence = reasons.joined(separator: " · ")
        func contains(_ words: [String]) -> Bool {
            words.contains { text.contains($0) }
        }
        if assessment.recommendation == .junk {
            return Decision(category: .junk, explanation: "Multiple phishing indicators. Verify independently.")
        }
        if !link && !offer && !reward {
            let code = contains(["verification code", "security code", "one-time code", "one time password", " otp ", "otp:", "otp is", "login code"])
                && text.range(of: #"(?:^|[^0-9])[0-9]{4,8}(?:[^0-9]|$)"#, options: .regularExpression) != nil
            if code || contains(["appointment reminder", "your appointment", "appointment confirmed", "your order has shipped", "payment received"]) {
                return Decision(category: .transaction, explanation: code ? "Verification code" : "Appointment, payment or order update")
            }
        }

        // The model supplements rules only when several risk signals agree.
        if reasons.count >= 2 && (urgent || reward || inputs["credentials"] == 1) && !(assessment.suspiciousURL && !offer && !reward && inputs["credentials"] != 1) {
            let threshold = sensitivity == 0 ? 0.85 : sensitivity == 2 ? 0.45 : 0.60
            guard let features = try? MLDictionaryFeatureProvider(dictionary: inputs),
                  let model, let prediction = try? model.prediction(from: features),
                  let score = prediction.featureValue(for: "risk")?.doubleValue, score.isFinite else {
                return Decision(category: .uncertain, explanation: "Model unavailable. No junk decision.")
            }
            if score >= threshold {
                return Decision(category: .junk, explanation: "On-device model • " + evidence)
            }
        }
        if offer { return Decision(category: .promotion, explanation: evidence) }
        if reasons.isEmpty && contains(["see you", "lunch", "on my way", "are you free", "dinner", "how are you"]) {
            return Decision(category: .legitimate, explanation: "Conversational wording with no recognized warnings.")
        }
        return Decision(category: .uncertain, explanation: reasons.isEmpty ?
            "No clear match. Normal delivery." : "Insufficient evidence • " + evidence)
    }
}
