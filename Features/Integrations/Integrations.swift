import SwiftUI

struct IntegrationLinks: View {
    @AppStorage("confirmedSetup") private var confirmed = false

    var body: some View {
        ForEach(ProviderRegistry.visible) { provider in
            let status = provider.status(userConfirmed: confirmed)
            NavigationLink {
                IntegrationDetails(provider: provider)
            } label: {
                Notice(symbol: provider.icon, title: provider.name, detail: status.rawValue,
                       color: status == .comingSoon ? .secondary : .blue)
            }
        }
    }
}

struct Integrations: View {
    var body: some View {
        List {
            Section { IntegrationLinks() } footer: {
                Text("You choose which services to use. ClearInbox never scans your installed apps.")
            }
        }.navigationTitle("Integrations")
    }
}

private struct IntegrationDetails: View {
    let provider: Provider
    @AppStorage("confirmedSetup") private var confirmed = false

    var body: some View {
        List {
            Section {
                Notice(symbol: provider.icon, title: provider.status(userConfirmed: confirmed).rawValue,
                       detail: provider.requirements)
                if provider.availability == .messagesEvent {
                    NavigationLink("Setup and recovery") { SetupGuide() }
                    Text(confirmed ? "You confirmed setup. Check iPhone Settings to verify it is still selected." :
                         "Already selected ClearInbox? Record your confirmation in the setup guide.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            if !provider.capabilities.isEmpty {
                Section("Supported actions") {
                    ForEach(Capability.allCases.filter { provider.capabilities.contains($0) }, id: \.self) {
                        Label($0.rawValue, systemImage: "checkmark")
                    }
                }
            }
            Section("Privacy") { Text(provider.privacy) }
            Section("Limitations") { Text(provider.limitations) }
        }.navigationTitle(provider.name).navigationBarTitleDisplayMode(.inline)
    }
}
