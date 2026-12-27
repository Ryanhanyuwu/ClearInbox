import SwiftUI
import SwiftData

struct Activity: View {
    @Query private var totals: [Totals]
    @AppStorage("countChecks") private var counting = true

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Recovery()
                } header: { Text("Apple Messages") } footer: {
                    Text("Filtered texts stay in Messages. ClearInbox receives no filtering history.")
                }
                Section("Manual checks") {
                    if let counts = totals.first, counts.checks > 0 {
                        LabeledContent("Analyzed", value: counts.checks.formatted())
                        LabeledContent("Flagged", value: counts.flagged.formatted())
                    } else {
                        Text("No saved counts.").foregroundStyle(.secondary)
                    }
                    if !counting { Text("Counting is paused in Settings.").font(.footnote) }
                }
                Section("Email") {
                    EmptyPanel(symbol: "tray", title: "No email activity",
                               detail: "Gmail and Outlook connections aren’t available yet.")
                }
            }.navigationTitle("Activity")
        }
    }
}
