import Foundation

enum IntegrationStatus: String {
    case setupRequired = "Setup required"
    case unverified = "Activation unverified"
    case connected = "Connected"
    case disconnected = "Disconnected"
    case expired = "Authorization expired"
    case error = "Error"
    case comingSoon = "Coming soon"
}

enum Capability: String, CaseIterable {
    case filterEvent = "Filter eligible SMS and MMS"
    case authenticate = "Authorize account"
    case list = "List eligible messages"
    case quarantine = "Quarantine messages"
    case restore = "Restore messages"
    case unsubscribeInfo = "Review unsubscribe options"
    case disconnect = "Disconnect account"
}

struct Provider: Identifiable {
    enum ID: String { case messages, gmail, outlook }
    enum Availability { case messagesEvent, mailbox, planned }

    let id: ID
    let name: String
    let icon: String
    let availability: Availability
    let capabilities: Set<Capability>
    let requirements: String
    let privacy: String
    let limitations: String

    func status(userConfirmed: Bool = false, account: AccountCheck? = nil) -> IntegrationStatus {
        switch availability {
        case .planned: return .comingSoon
        case .messagesEvent: return userConfirmed ? .unverified : .setupRequired
        case .mailbox:
            guard let account, account.provider == id else { return .unverified }
            switch account.result {
            case .authorized: return .connected
            case .noAccount: return .disconnected
            case .expired: return .expired
            case .failed: return .error
            }
        }
    }
}

enum ProviderRegistry {
    static let messages = Provider(
        id: .messages, name: "Apple Messages", icon: "message.fill",
        availability: .messagesEvent, capabilities: [.filterEvent],
        requirements: "Select ClearInbox in iPhone Settings. No account is required.",
        privacy: "iOS sends eligible texts from unknown senders to the on-device filter. No message history is shared with the app.",
        limitations: "No inbox browsing, automatic iMessage checks or access to other apps’ notifications. Only iOS controls delivery."
    )

    private static func planned(_ id: Provider.ID, _ name: String, _ icon: String, _ account: String) -> Provider {
        Provider(id: id, name: name, icon: icon, availability: .planned, capabilities: [],
                 requirements: "Future access would require your permission for a " + account + " account.",
                 privacy: "ClearInbox has no access to your account or email.",
                 limitations: "Sign-in, filtering, recovery and unsubscribe tools are unavailable.")
    }

    static var visible: [Provider] {
        #if DEBUG
        return all
        #else
        return all.filter { $0.availability != .planned }
        #endif
    }

    static let all = [messages, planned(.gmail, "Gmail", "envelope.fill", "Google"),
                      planned(.outlook, "Outlook", "tray.full.fill", "Microsoft")]
}
