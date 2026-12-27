import Foundation
import IdentityLookup

enum MessageRouting {
    static func action(for category: MessageCategory) -> ILMessageFilterAction {
        switch category {
        case .legitimate, .uncertain: return .allow
        case .junk: return .junk
        case .promotion: return .promotion
        case .transaction: return .transaction
        }
    }

    // Unlike manual analysis, incoming queries require both fields.
    static func response(sender: String?, body: String?, policy: Policy,
                         classify: (String, String, Policy) throws -> Decision = Filter.check)
        -> ILMessageFilterQueryResponse {
        let response = ILMessageFilterQueryResponse()
        response.action = .allow
        guard let sender, !sender.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let body, !body.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let decision = try? classify(sender, body, policy) else { return response }
        response.action = action(for: decision.category)
        return response
    }
}
