import SwiftUI
import SwiftData

struct InboxSettings: View {
    @Binding var profile: Personalization
    @AppStorage("appearance") private var appearance = AppAppearance.system
    @AppStorage("countChecks") private var counting = true
    @AppStorage("clearOnExit") private var clear = false
    @Query private var totals: [Totals]
    @State private var resetting = false
    @Environment(\.modelContext) private var context
    @State private var failed = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Connections") {
                    NavigationLink { Integrations() } label: {
                        Label("Integrations", systemImage: "antenna.radiowaves.left.and.right")
                    }.accessibilityIdentifier("settings.integrations")
                }
                Section {
                    NavigationLink("Personalization") { PersonalizationSettings(profile: $profile) }
                    Link("Privacy policy", destination: URL(string: "https://github.com/Ryanhanyuwu/ClearInbox/blob/main/Documentation/Privacy.md")!)
                    Toggle("Count manual checks", isOn: $counting)
                    Toggle("Clear Analyze in background", isOn: $clear)
                } header: { Text("Privacy") } footer: {
                    Text("Checks happen on this device. Manual counts exclude message text. Rules and optional personalization feedback are saved separately on this device.")
                }
                Section {
                    Button("Reset manual counts", role: .destructive) { resetting = true }
                        .disabled((totals.first?.checks ?? 0) == 0)
                } header: { Text("Data management") } footer: {
                    Text("To remove a saved rule, swipe left on it in Rules.")
                }
                Section("Display") {
                    Picker("Appearance", selection: $appearance) {
                        ForEach(AppAppearance.allCases, id: \.self) { option in
                            Text(option.rawValue).tag(option)
                        }
                    }
                }
                Section("Application information") {
                    LabeledContent("App", value: "ClearInbox")
                    if let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String,
                       let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String {
                        LabeledContent("Version", value: version + " (" + build + ")")
                    }
                    DisclosureGroup("Spam detection · " + ModelDefaults.version) {
                        Text("Checks run on this device. The model was trained on normalized, deduplicated public English SMS. Your messages never train this model. Newer scams and other languages may be missed.")
                        Text("SMS Spam Collection, T. Almeida and J. Hidalgo (2011), UCI Machine Learning Repository. Features were transformed to train a calibrated classifier.")
                        Link("Dataset source", destination: URL(string: "https://doi.org/10.24432/C5CC84")!)
                        Link("CC BY 4.0 license", destination: URL(string: "https://creativecommons.org/licenses/by/4.0/")!)
                    }
                }
                Section("Support") {
                    NavigationLink { SetupGuide() } label: {
                        Label("Setup and recovery", systemImage: "questionmark.circle")
                    }
                    DisclosureGroup("Filtering isn’t working") {
                        Text("Confirm ClearInbox is selected in Messages settings. Only eligible texts from unknown senders are screened. Check trusted senders and sensitivity in Rules. If a rule won’t save, check free storage and the app’s signing configuration.")
                    }
                    DisclosureGroup("A message was misclassified") {
                        Text("Review Junk or Spam in Messages. To correct future checks, add the exact sender in Rules. Only trust identities you’ve independently verified.")
                    }
                }
            }.navigationTitle("Settings")
            .confirmationDialog("Reset manual counts?", isPresented: $resetting, titleVisibility: .visible) {
                Button("Reset counts", role: .destructive) {
                    for total in totals { total.checks = 0; total.flagged = 0 }
                    do { try context.save() } catch { context.rollback(); failed = true }
                }
            }
            .alert("Couldn’t reset counts", isPresented: $failed) {
                Button("OK") {}
            } message: { Text("Check available storage and try again.") }
        }
    }
}
