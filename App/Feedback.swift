import Foundation

extension Personalization {
    mutating func vote(spam: Bool, sender: String, topic: Topic?) {
        guard enabled else { return }
        for key in Self.keys(sender: sender, topic: topic) {
            guard votes[key] != nil || votes.count < 1024 else { continue }
            let value = min(20, max(-20, votes[key] ?? 0)) + (spam ? 1 : -1)
            votes[key] = value == 0 ? nil : min(20, max(-20, value))
        }
    }
}
