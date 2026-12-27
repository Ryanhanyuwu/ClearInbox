import Foundation
import IdentityLookup

enum AppleMessagesAdapter {
    static func action(for category: MessageCategory) -> ILMessageFilterAction {
        switch category {
        case .legitimate, .uncertain: return .allow
        case .junk: return .junk
        case .promotion: return .promotion
        case .transaction: return .transaction
        }
    }

    static func incoming(sender: String?, body: String?, policy: Policy,
                         classify: (String, String, Policy) throws -> Decision = Filter.check) -> Decision {
        guard let sender, !sender.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return Decision(category: .uncertain, reason: .missingSender)
        }
        guard let body, !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return Decision(category: .uncertain, reason: .missingBody)
        }
        do { return try classify(sender, body, policy) }
        catch { return Decision(category: .uncertain, reason: .classificationFailed) }
    }

    static func response(sender: String?, body: String?, policy: Policy,
                         classify: (String, String, Policy) throws -> Decision = Filter.check)
        -> ILMessageFilterQueryResponse {
        let response = ILMessageFilterQueryResponse()
        response.action = action(for: incoming(sender: sender, body: body, policy: policy, classify: classify).category)
        return response
    }
}
