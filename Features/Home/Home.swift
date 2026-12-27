import SwiftUI

struct Home: View {
    @Environment(\.colorScheme) private var appearance
    @Binding var tab: InboxTab
    let policy: Policy
    @AppStorage("confirmedSetup") private var confirmed = false

    var body: some View {
        NavigationStack {
            List {
                Section("Protection setup") {
                    NavigationLink {
                        SetupGuide()
                    } label: {
                        Notice(symbol: "shield",
                               title: confirmed ? "Setup recorded by you" : "Check SMS and MMS setup",
                               detail: confirmed ? "Activation is unverified. Check your selection in iPhone Settings." : "Check iPhone Settings for eligible texts. Activation is unverified.",
                               color: confirmed ? .teal : .blue)
                    }
                    .accessibilityIdentifier(appearance == .dark ? "setup.dark" : "setup.light")
                }
                Section {
                    PrimaryAction(title: "Analyze a message", symbol: "magnifyingglass") { tab = .analyze }
                }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                Section {
                    Button { tab = .rules } label: {
                        LabeledContent {
                            Text(policy.sensitivityName)
                        } label: { Label("Sensitivity", systemImage: "dial.medium") }
                    }
                    Button { tab = .rules } label: {
                        Label("Manage rules", systemImage: "slider.horizontal.3")
                    }
                    LabeledContent("Personalization", value: policy.personalization.enabled ? "On" : "Off")
                } header: { Text("Filtering") } footer: {
                    Text("Base spam threshold · " + policy.cutoff.formatted(.percent) + ". " + policy.preset.guidance)
                }
                Section("Integrations") { IntegrationLinks() }
            }.navigationTitle("ClearInbox")
        }
    }
}
