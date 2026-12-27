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
                    NavigationLink("Review filtering setup") { SetupGuide() }
                } header: { Text("Apple Messages") } footer: {
                    Text("Filtered texts stay in Messages. ClearInbox receives no filtering history.")
                }
                Section("Manual checks") {
                    if let counts = totals.first, counts.checks > 0 {
                        LabeledContent("Analyzed", value: counts.checks.formatted())
                        LabeledContent("Flagged in analysis", value: counts.flagged.formatted())
                    } else {
                        Text("No saved counts.").foregroundStyle(.secondary)
                    }
                    if !counting { Text("Counting is paused in Settings.").font(.footnote) }
                }
                #if DEBUG
                Section("Email") {
                    EmptyPanel(symbol: "tray", title: "No email activity",
                               detail: "Email integrations are coming soon.")
                }
                #endif
            }.navigationTitle("Activity")
        }
    }
}
