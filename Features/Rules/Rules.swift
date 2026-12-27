import SwiftUI

extension Kind {
    var title: String {
        switch self {
        case .trust: "Trusted senders"
        case .block: "Blocked senders"
        case .phrase: "Custom phrases"
        }
    }

    var symbol: String {
        switch self {
        case .trust: "person.crop.circle.badge.checkmark"
        case .block: "nosign"
        case .phrase: "text.quote"
        }
    }
}

struct Rules: View {
    @Binding var policy: Policy

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Sensitivity", selection: $policy.preset) {
                        ForEach(FilteringPreset.allCases, id: \.self) { preset in
                            Text(preset.name).tag(preset)
                        }
                    }
                    LabeledContent("Base spam threshold", value: policy.cutoff.formatted(.percent))
                    NavigationLink("Adjust thresholds") { ThresholdEditor(policy: $policy) }
                } header: { Text("Sensitivity") } footer: {
                    Text(policy.preset.guidance + (policy.flagsOffers ? " Recognized promotions are flagged by default." : " Promotions use risk checks by default."))
                }
                Section {
                    NavigationLink {
                        RuleBook(policy: $policy)
                    } label: {
                        Label("Custom rules", systemImage: "list.bullet.rectangle").badge(policy.ordered.count)
                    }
                    ForEach(Kind.allCases, id: \.self) { kind in
                        NavigationLink {
                            RuleList(policy: $policy, kind: kind)
                        } label: {
                            Label(kind.title, systemImage: kind.symbol)
                                .badge(policy.rules.filter { $0.kind == kind }.count)
                        }
                    }
                } header: { Text("Personal rules") } footer: {
                    Text("Trusted and blocked senders come first, then custom rules in order, then saved phrases.")
                }
                Section {
                    NavigationLink("Category preferences") { PersonalizationSettings(profile: $policy.personalization) }
                    Picker("Promotions", selection: $policy.flagPromotions) {
                        Text("Follow sensitivity").tag(nil as Bool?)
                        Text("Always flag").tag(Optional(true))
                        Text("Use risk score").tag(Optional(false))
                    }
                } header: { Text("Categories") } footer: {
                    Text("By default, Aggressive flags recognized promotions automatically. Other levels assess them for risk. Personal rules can override these checks.")
                }
            }.navigationTitle("Rules")
        }
    }
}

struct RuleList: View {
    @Binding var policy: Policy
    let kind: Kind
    @State private var input = ""
    private var items: [Rule] { policy.rules.filter { $0.kind == kind } }
    private var value: String { kind == .phrase ? Normalize.text(input) : Normalize.sender(input) }

    var body: some View {
        Form {
            Section {
                TextField(kind == .phrase ? "Phrase to flag" : "Exact sender", text: $input)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                if !input.isEmpty && value.isEmpty {
                    Text("Enter a valid number, email, sender name or phrase.").foregroundStyle(.secondary)
                } else if kind == .phrase && value.count < 4 && !value.isEmpty {
                    Text("Short phrases may match many messages.").foregroundStyle(.secondary)
                } else if kind != .phrase && policy.rules.contains(where: {
                    $0.kind != .phrase && $0.kind != kind && Normalize.sender($0.value) == value
                }) {
                    Text("This replaces the opposite sender rule.").foregroundStyle(.secondary)
                }
                Button(kind.rawValue) {
                    policy.add(kind, input)
                    input = ""
                }.disabled(value.isEmpty || items.contains { $0.value == value })
            } footer: {
                Text(kind == .phrase ? "Matches anywhere in the text, ignoring case." :
                    "Include the country code as displayed. Adding a sender replaces any earlier rule for that sender.")
            }
            Section {
                if items.isEmpty {
                    EmptyPanel(symbol: kind.symbol, title: "No rules here yet",
                               detail: kind == .trust ? "Only add senders you know. Trusted senders bypass all warnings." : "Add a rule above to personalize future checks.")
                } else {
                    ForEach(items, id: \.self) { rule in Text(rule.value).privacySensitive() }
                        .onDelete { offsets in
                            let removed = offsets.map { items[$0] }
                            policy.rules.removeAll { removed.contains($0) }
                        }
                }
            }
        }.navigationTitle(kind.title)
        .toolbar { if !items.isEmpty { EditButton() } }
    }
}

private struct ThresholdEditor: View {
    @Binding var policy: Policy
    @State private var percentages = ModelDefaults.thresholds.map { Int(($0 * 100).rounded()) }
    private var values: [Double] { percentages.map { Double($0) / 100 } }
    @Environment(\.dismiss) private var dismiss
    private let names = FilteringPreset.allCases.map(\.name)

    var body: some View {
        Form {
            Section {
                ForEach(names.indices, id: \.self) { i in
                    Stepper(names[i] + " " + values[i].formatted(.percent),
                            value: $percentages[i], in: 50...100)
                }
            } footer: {
                Text("Higher thresholds reduce false alarms. Keep Conservative above Balanced and Balanced above Aggressive. Only defaults were evaluated on held-out SMS.")
            }
            Button("Restore evaluated defaults") { percentages = ModelDefaults.thresholds.map { Int(($0 * 100).rounded()) } }
            Button("Save thresholds") {
                policy.customThresholds = values == ModelDefaults.thresholds ? nil : values
                dismiss()
            }.disabled(!Policy.validThresholds(values))
        }
        .navigationTitle("Thresholds")
        .onAppear { percentages = policy.thresholds.map { Int(($0 * 100).rounded()) } }
    }
}
