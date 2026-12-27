import Foundation

enum EvidenceSource: String {
    case rule = "Filtering rule"
    case model = "Spam model"
    case phishing = "Phishing check"
    case preference = "Personal preference"
    case fallback = "Fallback"
}

enum ReasonCode: String, Codable {
    case important, wanted, unwanted, personalSender, adjustedThreshold
    case missingBody, missingSender, classificationFailed, trustedSender, blockedSender, customRule, phrase
    case promotionPreference, phishing, verificationCode, transaction, modelSpam, modelBelowThreshold
    case inferenceUnavailable, promotion, personal, uncertain, spamCondition, riskCondition, urlCondition, categoryCondition

    var source: EvidenceSource {
        switch self {
        case .missingBody, .missingSender, .classificationFailed, .uncertain, .inferenceUnavailable: return .fallback
        case .modelSpam, .modelBelowThreshold, .spamCondition: return .model
        case .phishing, .riskCondition, .urlCondition: return .phishing
        case .important: return .rule
        case .wanted, .unwanted, .personalSender, .adjustedThreshold, .promotionPreference, .trustedSender, .blockedSender: return .preference
        case .customRule, .phrase, .verificationCode, .transaction, .promotion, .personal, .categoryCondition: return .rule
        }
    }

    var summary: String {
        switch self {
        case .important: return "This may be an important update. Review it independently before taking action."
        case .wanted: return "You chose to keep messages in this category."
        case .unwanted: return "You chose to filter this category. This preference alone does not indicate fraud."
        case .personalSender: return "You chose to allow this sender in your personal preferences."
        case .adjustedThreshold: return "Repeated feedback adjusted the local spam threshold."
        case .missingBody: return "There’s no message text to check."
        case .missingSender: return "The incoming message has no sender. Normal delivery applies."
        case .classificationFailed: return "The check couldn’t finish. Normal delivery applies."
        case .trustedSender: return "The sender is on your trusted list. This bypasses automatic filtering."
        case .blockedSender: return "The sender matches your blocked sender list."
        case .customRule: return "The first matching custom rule determined the result."
        case .phrase: return "The message contains a phrase you chose to flag."
        case .promotionPreference: return "The message contains an offer that your promotion settings flag as junk."
        case .phishing: return "Several warning signs suggest a possible scam. Verify the request independently."
        case .verificationCode: return "The message contains verification wording and a possible numeric code."
        case .transaction: return "The wording resembles an appointment, payment or order update."
        case .modelSpam: return "The model found patterns common in spam. Its estimate reached the filtering threshold."
        case .modelBelowThreshold: return "The spam estimate was below the filtering threshold."
        case .inferenceUnavailable: return "No spam estimate was available and the remaining checks were inconclusive."
        case .promotion: return "The message contains wording commonly used in sales or discounts."
        case .personal: return "The wording resembles an everyday conversation."
        case .uncertain: return "There wasn’t enough evidence to classify this message as spam."
        case .spamCondition: return "The spam estimate met a threshold in your rule."
        case .riskCondition: return "The phishing score met a threshold in your rule."
        case .urlCondition: return "A potentially misleading website address matched your rule."
        case .categoryCondition: return "The initial message category matched your rule."
        }
    }
}

struct Decision {
    let category: MessageCategory
    let reason: ReasonCode
    var phishing: PhishingAssessment?
    var prediction: SpamPrediction?
    var ruleID: UUID?
    var conditionIDs: [UUID] = []
    var supporting: [ReasonCode] = []
    var junk: Bool { category == .junk }
    var codes: [ReasonCode] { [reason] + supporting }
    var explanation: String { reason.summary }

    var title: String {
        switch reason {
        case .unwanted, .promotionPreference: return "Unwanted by preference"
        case .wanted, .personalSender: return "Kept by preference"
        default: return category.rawValue
        }
    }

    var recommendation: String {
        if reason == .unwanted || reason == .promotionPreference { return "Review in Junk if you change your mind." }
        if junk { return "Keep in Junk and verify before responding." }
        if let risk = phishing, risk.level != .low {
            return "Verify through a known channel before replying or following a link."
        }
        switch category {
        case .promotion: return "Review in Promotions."
        case .transaction: return "Review in Transactions. Keep verification codes private."
        case .legitimate: return "Allow normal delivery."
        case .uncertain: return "Allow normal delivery and review if unexpected."
        case .junk: return "Keep in Junk."
        }
    }
}

// Opt-in projection for future authorized providers. Never persisted by Messages.
// No sender, body, links, phrase values, feature buckets or free-form rule names.
struct DecisionRecord: Codable, Equatable {
    let schemaVersion: Int
    let category: MessageCategory
    let reasons: [ReasonCode]
    let ruleID: UUID?
    let conditionIDs: [UUID]
    let modelVersion: String?
    let spamProbability: Double?
    let modelCutoff: Double?
    let phishingScore: Int?
    let observedIndicators: [PhishingIndicator]
}

extension ClassificationEngine.Report {
    var modelCutoff: Double? {
        guard reasonCodes.contains(.modelSpam) || reasonCodes.contains(.modelBelowThreshold) else { return nil }
        return decision.reason == .customRule ? ModelDefaults.thresholds[1] : threshold
    }

    var record: DecisionRecord {
        DecisionRecord(schemaVersion: 1, category: finalDecision, reasons: reasonCodes,
                       ruleID: decision.ruleID, conditionIDs: decision.conditionIDs,
                       modelVersion: spamProbability == nil ? nil : modelVersion,
                       spamProbability: spamProbability, modelCutoff: modelCutoff,
                       phishingScore: decision.phishing?.score,
                       observedIndicators: decision.phishing?.indicators ?? [])
    }
}
