import Foundation

enum Topic: String, Codable, CaseIterable {
    case retail = "Retail promotions"
    case restaurant = "Restaurant promotions"
    case newsletter = "Newsletters"
    case political = "Political messaging"
    case survey = "Surveys"
    case recruiting = "Recruiting advertisements"
    case financial = "Financial promotions"
    case other = "Other offers"

    static func important(_ facts: Facts) -> Bool {
        let words = facts.words
        func has(_ terms: String...) -> Bool { !words.isDisjoint(with: terms) }
        func contains(_ phrases: String...) -> Bool { phrases.contains { facts.text.contains($0) } }
        return has("otp", "school", "student", "appointment", "prescription", "clinic", "hospital",
               "receipt", "shipped", "delivered", "transaction", "passcode", "authentication")
            || contains("verification code", "security code", "one-time code", "one time code",
                        "one time password", "login code", "sign-in code", "bank alert", "fraud alert",
                        "card alert", "balance alert", "financial alert", "account alert", "payment received",
                        "payment due", "your order", "order confirmed", "was charged", "direct deposit",
                        "medical reminder", "parent conference", "purchase alert", "card ending")
    }

    static func detect(_ facts: Facts) -> Topic? {
        guard !important(facts) else { return nil }
        let words = facts.words
        func has(_ terms: String...) -> Bool { !words.isDisjoint(with: terms) }
        func contains(_ phrases: String...) -> Bool { phrases.contains { facts.text.contains($0) } }
        if has("election", "ballot", "candidate") || contains("vote for", "political campaign") { return .political }
        if has("survey", "questionnaire") { return .survey }
        if has("newsletter", "newsletters") || contains("weekly digest") { return .newsletter }
        if has("hiring", "recruiting") || contains("job opening", "job offer", "apply for this job") { return .recruiting }
        let offer = has("sale", "discount", "coupon", "deal", "offer", "promo", "offers", "deals")
            || contains("% off", "shop now", "buy one", "pre-approved", "apply now", "save big")
        guard offer else { return nil }
        if has("credit", "loan", "mortgage", "finance", "apr", "loans") { return .financial }
        if has("pizza", "meal", "restaurant", "burger", "dining", "takeout", "dinner", "lunch") { return .restaurant }
        if has("store", "retail", "sale", "coupon", "shopping", "discount") || contains("shop now", "% off") { return .retail }
        return .other
    }
}

enum TopicChoice: String, Codable, CaseIterable {
    case automatic = "Automatic", keep = "Keep", filter = "Filter"
}

struct Personalization: Codable, Equatable {
    var enabled = false
    var choices: [Topic: TopicChoice] = [:]
    var allowed: Set<String> = []
    var votes: [String: Int] = [:]

    static func keys(sender: String, topic: Topic?) -> [String] {
        let id = Normalize.sender(sender)
        var keys = [String]()
        if !id.isEmpty { keys.append("sender/" + id) }
        if let email = Normalize.email(id), let domain = email.split(separator: "@").last {
            keys.append("domain/" + domain)
        }
        if let topic { keys.append("topic/" + topic.rawValue) }
        return keys + ["general"]
    }

    func cutoff(_ base: Double, sender: String, topic: Topic?) -> Double {
        guard enabled else { return base }
        // Only the most specific sufficiently supported preference applies.
        for key in Self.keys(sender: sender, topic: topic) {
            let balance = min(20, max(-20, votes[key] ?? 0))
            guard abs(balance) >= 6 else { continue }
            let scale = key == "general" ? 0.0005 : 0.002
            return min(1, max(0.5, base - Double(balance) * scale))
        }
        return base
    }
}
