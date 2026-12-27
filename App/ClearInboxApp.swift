import SwiftUI
import SwiftData

@Model final class Totals {
    var checks = 0
    var flagged = 0
    init() {}
}

@main struct ClearInboxApp: App {
    var body: some Scene {
        WindowGroup { Home() }.modelContainer(for: Totals.self)
    }
}

struct Home: View {
    @State private var policy = Policy.read()
    @State private var failed = false
    @State private var tab = 0
    @Query private var totals: [Totals]

    var body: some View {
        TabView(selection: $tab) {
            NavigationStack {
                List {
                    Section {
                        Label("Private by design", systemImage: "shield.lefthalf.filled")
                            .font(.title2.bold()).foregroundStyle(.teal)
                        Text("Check suspicious texts on this device. Message bodies stay out of your history.")
                        Button("Analyze a message") { tab = 1 }
                    }
                    Section("Set up SMS & MMS filtering") {
                        Text("In Settings, search for Unknown & Spam or open Messages → Unknown & Spam. Enable unknown sender filtering if needed and select ClearInbox.")
                        Text("Only eligible unknown senders are screened. Review Junk in Messages to recover mistakes. iMessages aren’t screened.")
                    }
                    Section("Manual activity") {
                        LabeledContent("Checks", value: String(totals.first?.checks ?? 0))
                        LabeledContent("Flagged", value: String(totals.first?.flagged ?? 0))
                        Button("Reset counts", role: .destructive) {
                            totals.first?.checks = 0
                            totals.first?.flagged = 0
                        }
                    }
                }.navigationTitle("ClearInbox")
            }.tabItem { Label("Overview", systemImage: "house") }.tag(0)
            Analyze(policy: $policy).tabItem { Label("Analyze", systemImage: "magnifyingglass") }.tag(1)
            Rules(policy: $policy).tabItem { Label("Rules", systemImage: "slider.horizontal.3") }.tag(2)
        }
        .tint(.teal)
        .onChange(of: policy.rules) { save() }
        .onChange(of: policy.sensitivity) { save() }
        .alert("Rules unavailable to Messages", isPresented: $failed) {
            Button("OK") {}
        } message: { Text("Changes are in memory only. Check App Group signing and storage.") }
    }

    func save() {
        do { try policy.publish() } catch { failed = true }
    }
}
