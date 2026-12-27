import XCTest
@testable import ClearInbox

final class IntegrationTests: XCTestCase {
    func testRegistryHasNoImplicitConnections() {
        let all = ProviderRegistry.all
        XCTAssertEqual(Set(all.map(\.id)).count, all.count)
        XCTAssertEqual(ProviderRegistry.messages.capabilities, [.filterEvent])
        XCTAssertEqual(ProviderRegistry.messages.status(), .setupRequired)
        for provider in all {
            let check = AccountCheck(provider: provider.id, result: .authorized)
            XCTAssertEqual(provider.status(userConfirmed: true, account: check),
                           provider.id == .messages ? .unverified : .comingSoon)
            if provider.id != .messages { XCTAssertTrue(provider.capabilities.isEmpty) }
        }
    }

    private let mailbox = Provider(id: .gmail, name: "Fixture", icon: "tray", availability: .mailbox,
                                   capabilities: Set(Capability.allCases), requirements: "", privacy: "", limitations: "")

    func testStatusRequiresMatchingEvidence() {
        XCTAssertEqual(mailbox.status(), .unverified)
        XCTAssertEqual(mailbox.status(account: AccountCheck(provider: .outlook, result: .authorized)), .unverified)
        let checks: [(AccountCheck.Result, IntegrationStatus)] = [
            (.authorized, .connected), (.noAccount, .disconnected), (.expired, .expired), (.failed, .error)
        ]
        for (result, expected) in checks {
            XCTAssertEqual(mailbox.status(account: AccountCheck(provider: .gmail, result: result)), expected)
        }
    }

    private struct Listing: EligibleMailListing {
        let provider = Provider.ID.gmail
        let result: AccountCheck.Result
        func checkAuthorization() async -> AccountCheck.Result { result }
        func authenticate() async throws {}
        func disconnect() async throws {}
        func eligibleMessages(cursor: String?) async throws -> MailPage { MailPage(messages: [], nextCursor: nil) }
    }

    func testCapabilitiesRequireAvailabilityAuthorizationAndImplementation() async {
        let adapter = Listing(result: .authorized)
        for provider in ProviderRegistry.all {
            let actions = await adapter.availableActions(for: provider)
            XCTAssertTrue(actions.isEmpty)
        }
        let actions = await adapter.availableActions(for: mailbox)
        XCTAssertEqual(actions, [.disconnect, .list])
        let expired = await Listing(result: .expired).availableActions(for: mailbox)
        XCTAssertEqual(expired, [.authenticate, .disconnect])
    }

    func testPresetsPreserveOverrides() throws {
        var policy = Policy()
        XCTAssertEqual(policy.preset, .balanced)
        for preset in FilteringPreset.allCases {
            policy.preset = preset
            XCTAssertEqual(policy.cutoff, ModelDefaults.thresholds[preset.rawValue])
            XCTAssertEqual(policy.flagsOffers, preset == .aggressive)
            XCTAssertEqual(try JSONDecoder().decode(Policy.self, from: JSONEncoder().encode(policy)).preset, preset)
        }
        policy.customThresholds = [0.99, 0.89, 0.75]
        policy.flagPromotions = false
        policy.preset = .aggressive
        XCTAssertFalse(policy.flagsOffers)
        XCTAssertEqual(policy.cutoff, 0.75)
    }
}
