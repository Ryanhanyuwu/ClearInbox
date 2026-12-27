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
    var rules: [Rule] = []
    var sensitivity = 1
    static var file: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: "group.org.example.ClearInbox")?
            .appendingPathComponent("policy.json")
    }

    static func read() -> Policy {
        guard let file, let data = try? Data(contentsOf: file),
              let policy = try? JSONDecoder().decode(Self.self, from: data) else { return Policy() }
        return policy
    }

    func publish() throws {
        guard let file = Self.file else { throw CocoaError(.fileNoSuchFile) }
        try JSONEncoder().encode(self).write(to: file, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }
}

struct Decision {
    let junk: Bool
    let explanation: String
}

enum Filter {
    static let model: MLModel? = {
        guard let url = Bundle.main.url(forResource: "Risk", withExtension: "mlmodelc") else { return nil }
        return try? MLModel(contentsOf: url)
    }()

    static func check(_ sender: String, _ body: String, _ policy: Policy) -> Decision {
        let id = sender.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let text = body.lowercased()
        if !id.isEmpty, let match = policy.rules.first(where: { $0.kind != .phrase && $0.value == id }) {
            return Decision(junk: match.kind == .block, explanation: "Matched your rule • " + match.kind.rawValue)
        }
        if policy.rules.contains(where: { $0.kind == .phrase && text.contains($0.value) }) {
            return Decision(junk: true, explanation: "Matched a phrase you flagged.")
        }
        let signals = [
            ("link", "Web link", ["http://", "https://", "www."]),
            ("urgent", "Urgency", ["urgent", "act now", "immediately", "suspended"]),
            ("credentials", "Account access", ["password", "verify your", "sign in", "login"]),
            ("prize", "Reward offer", ["claim your", "winner", "prize"]),
            ("promotion", "Promotion", ["% off", "sale ends", "shop now", "discount"])
        ]
        var inputs = [String: Double]()
        var reasons = [String]()
        for (key, reason, words) in signals {
            let found = words.contains { text.contains($0) }
            inputs[key] = found ? 1 : 0
            if found { reasons.append(reason) }
        }
        let features = try? MLDictionaryFeatureProvider(dictionary: inputs)
        let prediction = features.flatMap { try? model?.prediction(from: $0) }
        let score = prediction?.featureValue(for: "risk")?.doubleValue
        let phishing = inputs["link"] == 1 && inputs["credentials"] == 1
        let threshold = policy.sensitivity == 0 ? 0.85 : policy.sensitivity == 2 ? 0.45 : 0.60
        let promotion = (policy.flagPromotions ?? (policy.sensitivity == 2)) && inputs["promotion"] == 1
        let flagged = phishing || (score ?? 0) >= threshold || promotion
        let basis = phishing ? "Possible phishing" :
            (promotion ? "Promotion rule" :
                (score == nil ? "Rules only • model unavailable" : "On-device model"))
        return Decision(junk: flagged, explanation: basis + "\n" +
            (reasons.isEmpty ? "No recognized warning signs." : reasons.joined(separator: " · ")))
    }
}
