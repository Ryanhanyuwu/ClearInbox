import Foundation

enum Field: String, Codable, CaseIterable {
    case phone = "Phone number", email = "Email address", domain = "Sender domain"
    case keyword = "Keyword", phrase = "Phrase", url = "Suspicious URL"
    case category = "Message category", spam = "Spam probability", phishing = "Phishing risk"
}

struct Condition: Codable, Equatable, Identifiable {
    var id = UUID()
    var field: Field = .keyword
    var value = ""

    var key: String? {
        guard value.utf8.count <= 256 else { return nil }
        let text = Normalize.text(value)
        switch field {
        case .phone: return Normalize.phone(value)
        case .email: return Normalize.email(value)
        case .domain: return Normalize.domain(value)
        case .keyword: return Normalize.words(text) == [text] ? text : nil
        case .phrase: return text.isEmpty ? nil : text
        case .url: return value.isEmpty ? "present" : nil
        case .category: return MessageCategory(rawValue: value)?.rawValue
        case .spam, .phishing:
            guard let percent = Int(value), (1...100).contains(percent) else { return nil }
            return String(percent)
        }
    }

    func matches(_ facts: Facts) -> Bool {
        guard let key else { return false }
        switch field {
        case .phone, .email: return facts.sender == key
        case .domain: return facts.domain == key
        case .keyword: return facts.words.contains(key)
        case .phrase: return facts.text.contains(key)
        case .url: return facts.suspicious
        case .category: return facts.category.rawValue == key
        case .spam: return facts.spam >= (Int(key) ?? 101)
        case .phishing: return facts.phishing >= (Int(key) ?? 101)
        }
    }

    var broad: Bool {
        switch field {
        case .category, .url, .domain: return true
        case .spam, .phishing: return (Int(value) ?? 0) < 30
        case .keyword, .phrase:
            let word = Normalize.text(value)
            return word.count < 4 || ["your", "this", "from", "with", "http", "https", "code"].contains(word)
        default: return false
        }
    }
}

struct Facts {
    let sender: String
    let text: String
    let category: MessageCategory
    let words: Set<String>
    let suspicious: Bool
    let spam: Int
    let phishing: Int
    var domain: String? { sender.contains("@") ? sender.components(separatedBy: "@").last : nil }

    init(sender: String, text: String, category: MessageCategory, signals: [String: Double]) {
        self.sender = sender
        self.text = text
        self.category = category
        words = Set(Normalize.words(text))
        suspicious = Normalize.suspiciousURL(text)
        spam = Int((SpamEstimate.probability(signals) * 100).rounded())
        let link = signals["link"] == 1
        let credentials = signals["credentials"] == 1 || text.contains("confirm your account") ||
            text.contains("update payment") || text.contains("pay a fee")
        phishing = min(100, (suspicious ? 50 : link ? 20 : 0) +
            (credentials ? 35 : 0) + (link && credentials ? 25 : 0) +
            (signals["urgent"] == 1 ? 15 : 0))
    }
}

enum RuleAction: String, Codable, CaseIterable {
    case allow = "Allow", protect = "Protect from filtering", junk = "Junk"
    case promotion = "Promotion", transaction = "Transaction"

    var category: MessageCategory {
        switch self {
        case .allow, .protect: return .legitimate
        case .junk: return .junk
        case .promotion: return .promotion
        case .transaction: return .transaction
        }
    }
}

enum Combination: String, Codable, CaseIterable {
    case all = "All (AND)", any = "Any (OR)"
}

struct CustomRule: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = ""
    var enabled = true
    var combination: Combination = .all
    var conditions = [Condition()]
    var action: RuleAction = .junk

    var valid: Bool {
        !Normalize.text(name).isEmpty && name.utf8.count <= 128 &&
            (1...12).contains(conditions.count) && Set(conditions.map(\.id)).count == conditions.count &&
            conditions.allSatisfy { $0.key != nil }
    }

    func matches(_ facts: Facts) -> Bool {
        guard enabled && valid else { return false }
        return combination == .all ? conditions.allSatisfy { $0.matches(facts) } :
            conditions.contains { $0.matches(facts) }
    }

    // A pair of AND groups cannot overlap when an exclusive field disagrees.
    private var alternatives: [[Condition]] {
        combination == .all ? [conditions] : conditions.map { [$0] }
    }

    private static func compatible(_ group: [Condition]) -> Bool {
        let senders = Set(group.filter { [.phone, .email].contains($0.field) }.compactMap(\.key))
        var domains = Set(group.filter { $0.field == .domain }.compactMap(\.key))
        if let sender = senders.first {
            if sender.contains("@") { domains.insert(sender.components(separatedBy: "@").last ?? "") }
            else if !domains.isEmpty { return false }
        }
        let categories = Set(group.filter { $0.field == .category }.compactMap(\.key))
        return senders.count <= 1 && domains.count <= 1 && categories.count <= 1
    }

    func warnings(in policy: Policy) -> [String] {
        guard valid else { return ["Enter a name and valid conditions. Use one word per keyword and 1–100 for thresholds."] }
        var notes = [String]()
        if combination == .all && !Self.compatible(conditions) {
            notes.append("These conditions can’t all be true together.")
        }
        if alternatives.contains(where: { $0.allSatisfy(\.broad) }) {
            notes.append("Broad match. Add a more specific condition using All.")
        }
        for condition in conditions where [.phone, .email, .domain].contains(condition.field) {
            if policy.rules.contains(where: { rule in
                guard rule.kind != .phrase else { return false }
                let sender = Normalize.sender(rule.value)
                return condition.field == .domain ? sender.hasSuffix("@" + (condition.key ?? "")) : sender == condition.key
            }) { notes.append("A sender list takes priority over this rule."); break }
        }
        for other in policy.ordered where other.enabled && other.id != id && other.valid &&
            other.action.category != action.category {
            if alternatives.contains(where: { left in
                other.alternatives.contains { Self.compatible(left + $0) }
            }) {
                notes.append("Possible conflict with “\(other.name)”. The first matching rule wins.")
            }
        }
        return notes
    }
}

extension Policy {
    var ordered: [CustomRule] {
        get { custom ?? [] }
        set { custom = newValue }
    }

    mutating func upsert(_ rule: CustomRule) {
        guard rule.valid else { return }
        if let index = ordered.firstIndex(where: { $0.id == rule.id }) {
            ordered[index] = rule
        } else if ordered.count < 100 { ordered.append(rule) }
    }

    mutating func add(_ kind: Kind, _ raw: String) {
        let value = kind == .phrase ? Normalize.text(raw) : Normalize.sender(raw)
        guard !value.isEmpty else { return }
        rules.removeAll {
            if kind == .phrase { return $0.kind == .phrase && Normalize.text($0.value) == value }
            return $0.kind != .phrase && Normalize.sender($0.value) == value
        }
        rules.insert(Rule(kind: kind, value: value), at: 0)
    }
}
