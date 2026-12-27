import SwiftUI

struct Home: View {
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
                        Notice(symbol: confirmed ? "checkmark.shield" : "shield",
                               title: confirmed ? "Setup confirmed by you" : "Check SMS filtering",
                               detail: confirmed ? "Verify active filtering in iPhone Settings." : "Select ClearInbox in iPhone Settings to screen eligible texts.",
                               color: confirmed ? .teal : .blue)
                    }
                }
                Section {
                    PrimaryAction(title: "Analyze a message", symbol: "magnifyingglass") { tab = .analyze }
                }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)
                Section("Filtering") {
                    Button { tab = .rules } label: {
                        LabeledContent {
                            Text(policy.sensitivityName)
                        } label: { Label("Sensitivity", systemImage: "dial.medium") }
                    }
                    Button { tab = .rules } label: {
                        Label("Manage rules", systemImage: "slider.horizontal.3")
                    }
                }
                Section("Services") {
                    Label("SMS & MMS · Unknown senders", systemImage: "message")
                    NavigationLink { Integrations() } label: {
                        Notice(symbol: "envelope", title: "Gmail and Outlook",
                               detail: "Email connections are unavailable in this version.", color: .secondary)
                    }
                }
            }.navigationTitle("ClearInbox")
        }
    }
}
