import Foundation

enum PhishingIndicator: String, CaseIterable, Codable {
    case userinfo
    case misleadingHost
    case lookalike
    case brandMismatch
    case international
    case obfuscated
    case shortened
    case numericHost
    case insecure
    case credentials
    case urgent
    case payment
    case delivery
    case bank
    case government
    case prize
    case winnings
    case link

    var explanation: String {
        switch self {
        case .userinfo: return "Text before @ can disguise the destination host."
        case .misleadingHost: return "A brand appears in a hostname outside its listed domain."
        case .lookalike: return "A hostname resembles a familiar brand with different characters."
        case .brandMismatch: return "The named organization and the link domain may not match."
        case .international: return "An internationalized domain may use unfamiliar characters."
        case .obfuscated: return "The link contains disguised separators, encoding or hidden characters."
        case .shortened: return "A short link conceals its final destination."
        case .numericHost: return "The link uses a numeric address."
        case .insecure: return "The link uses unencrypted HTTP."
        case .credentials: return "The wording requests account access or sensitive details."
        case .urgent: return "The message pressures you to act quickly."
        case .payment: return "The message asks for money or payment details."
        case .delivery: return "A delivery issue is paired with a link or request for money."
        case .bank: return "A banking alert asks you to take action."
        case .government: return "A government or tax claim asks you to take action."
        case .prize: return "A prize or lottery claim invites a response."
        case .winnings: return "The message claims a win or lottery award."
        case .link: return "A link accompanies the request."
        }
    }
}

struct PhishingAssessment {
    enum Level: String { case low = "Low", medium = "Medium", high = "High" }
    enum Recommendation: String {
        case allow = "Use normal delivery"
        case review = "Keep for review and verify independently"
        case junk = "Move to Junk"
    }
    let score: Int
    let indicators: [PhishingIndicator]
    let suspiciousURL: Bool
    let hasLink: Bool
    let truncated: Bool
    var level: Level { score >= 75 ? .high : score >= 35 ? .medium : .low }
    var recommendation: Recommendation {
        switch level {
        case .low: return .allow
        case .medium: return .review
        case .high: return .junk
        }
    }
}

enum Phishing {
    static func assess(_ body: String) -> PhishingAssessment {
        let bytes = body.utf8.prefix(16384)
        let text = Normalize.text(String(decoding: bytes, as: UTF8.self))
        var truncated = body.utf8.count > bytes.count
        var links = [LinkInspector.Link]()
        var prose = [String]()
        var candidates = 0
        for token in text.split(whereSeparator: { $0.isWhitespace }) {
            if token.contains(".") || token.contains("://") || token.contains("%3a") || token.contains("。") || token.contains("．") || token.contains("｡") {
                candidates += 1
                if candidates <= 32, let link = LinkInspector.parse(String(token)) {
                    links.append(link)
                    continue
                }
                if candidates > 32 || token.utf8.count > 2048 { truncated = true }
            }
            prose.append(String(token))
        }
        let words = Normalize.words(prose.joined(separator: " "))
        let tokens = Set(words)
        let sentence = " " + words.joined(separator: " ") + " "
        func has(_ phrases: [String]) -> Bool {
            phrases.contains { sentence.contains(" " + $0 + " ") }
        }
        let linked = !links.isEmpty
        var flags = Set(links.flatMap { $0.indicators })
        let claimed = LinkInspector.brands.keys.filter { tokens.contains($0) }
        if claimed.contains(where: { brand in links.contains { !$0.belongs(to: brand) } }) {
            flags.insert(.brandMismatch)
        }
        let suspicious = !flags.isEmpty
        let deceptive = !flags.isDisjoint(with: [.userinfo, .lookalike, .misleadingHost, .brandMismatch, .obfuscated])
        let urgent = has(["urgent", "act now", "immediately", "right now", "last chance", "final notice",
                          "within 24 hours", "today only", "suspended", "avoid arrest", "pay now"])
        // Exclude negated advice without suppressing a separate request elsewhere.
        let requests = words.indices.compactMap { index -> String? in
            if index > 0 && ["never", "not", "t"].contains(words[index - 1]) { return nil }
            return words[index]
        }
        let requestWords = " " + requests.joined(separator: " ") + " "
        let credentials = ["verify your account", "verify your password", "confirm your account",
                               "enter your password", "send your password", "reply with your password",
                               "reply with your code", "send your code", "share your otp", "enter your pin",
                               "confirm your identity", "verify your identity", "update your details",
                               "enter your card", "provide your ssn", "provide your social security number",
                               "enter your banking details", "confirm your bank details", "sign in", "log in",
                               "provide your password", "send your pin", "send your ssn", "enter your ssn",
                               "reply with your pin", "enter your credit card", "send your verification code"]
            .contains { requestWords.contains(" " + $0 + " ") }
        let payment = has(["pay now", "pay immediately", "pay a fee", "pay the fee", "pay the fine",
                           "pay your", "pay shipping", "pay this fee", "pay toll", "pay tax", "send payment", "send money", "wire money", "transfer funds",
                           "update payment", "gift cards", "redelivery fee", "unpaid toll", "payment required",
                           "payment due", "outstanding balance", "pay a small fee"]) ||
            (tokens.contains("pay") && text.contains("$"))
        let request = linked || payment || credentials
        let delivery = request && has(["delivery failed", "failed delivery", "delivery attempt", "redelivery",
                                       "package is on hold", "parcel is on hold", "package held", "missed delivery",
                                       "delivery fee", "incorrect address", "undeliverable", "delivery suspended"])
        let bank = request && has(["bank", "banking", "chase", "wells fargo", "debit card", "credit card"]) &&
            (credentials || payment || has(["locked", "suspended", "unusual activity", "fraud alert", "unauthorized"]))
        let government = request && has(["irs", "hmrc", "government", "tax refund", "tax office", "dmv", "revenue service"])
        let prize = has(["prize", "lottery", "winner", "you won", "you have won", "reward"]) &&
            has(["claim", "reply win", "collect your", "pay shipping", "send money"])
        let winnings = prize && has(["you won", "you have won", "winner", "lottery"])
        if urgent { flags.insert(.urgent) }
        if payment { flags.insert(.payment) }
        if credentials { flags.insert(.credentials) }
        if delivery { flags.insert(.delivery) }
        if bank { flags.insert(.bank) }
        if government { flags.insert(.government) }
        if prize { flags.insert(.prize) }
        if winnings { flags.insert(.winnings) }
        if linked && (credentials || payment || delivery || bank || government || prize) { flags.insert(.link) }

        // Count a link once, even when it has several related anomalies.
        var score = deceptive ? 60 : suspicious ? 50 : linked ? 20 : 0
        if urgent { score += 15 }
        if credentials { score += linked ? 60 : 35 }
        if payment { score += urgent ? 60 : 35 }
        if delivery || bank || government { score += 40 }
        if prize { score += 45 }
        if winnings { score += 35 }
        // Link properties alone can never cause a High recommendation.
        if !(credentials || payment || delivery || bank || government || prize || (urgent && deceptive)) {
            score = min(score, 70)
        }
        return PhishingAssessment(score: min(score, 100),
            indicators: PhishingIndicator.allCases.filter { flags.contains($0) },
            suspiciousURL: suspicious, hasLink: linked, truncated: truncated)
    }
}
