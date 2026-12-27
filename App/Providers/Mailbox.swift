import Foundation

// A fresh result from the account adapter. Never infer authorization from a saved token.
struct AccountCheck {
    enum Result { case authorized, noAccount, expired, failed }
    let provider: Provider.ID
    let result: Result
}

struct MailPage {
    struct Message: Identifiable {
        let id: String
        let sender: String
        let text: String
    }
    let messages: [Message]
    let nextCursor: String?
}

// One adapter instance per account. Opt into individual operations through conformance.
protocol MailboxAdapter {
    var provider: Provider.ID { get }
    func checkAuthorization() async -> AccountCheck.Result
    func authenticate() async throws
    func disconnect() async throws
}

protocol EligibleMailListing: MailboxAdapter {
    func eligibleMessages(cursor: String?) async throws -> MailPage
}

protocol ReversibleQuarantine: MailboxAdapter {
    func quarantine(messageID: String) async throws -> String
    func restore(receipt: String) async throws
}

protocol UnsubscribeReading: MailboxAdapter {
    func unsubscribeOptions(messageID: String) async throws -> [URL]
}

extension MailboxAdapter {
    func availableActions(for descriptor: Provider) async -> Set<Capability> {
        guard descriptor.id == provider, descriptor.availability == .mailbox else { return [] }
        var actions: Set<Capability> = [.authenticate, .disconnect]
        if await checkAuthorization() == .authorized {
            actions.remove(.authenticate)
            if self is any EligibleMailListing { actions.insert(.list) }
            if self is any ReversibleQuarantine { actions.formUnion([.quarantine, .restore]) }
            if self is any UnsubscribeReading { actions.insert(.unsubscribeInfo) }
        }
        return actions.intersection(descriptor.capabilities)
    }
}
