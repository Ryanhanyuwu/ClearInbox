import SwiftUI

struct RuleBook: View {
    @Binding var policy: Policy
    @State private var draft: CustomRule?

    var body: some View {
        List {
            Section {
                Button { draft = CustomRule() } label: {
                    Label("New rule", systemImage: "plus.circle")
                }.disabled(policy.ordered.count >= 100)
                NavigationLink { RulePreview(policy: policy) } label: {
                    Label("Preview all rules", systemImage: "text.magnifyingglass")
                }
            } footer: {
                Text("The first enabled match wins after sender lists. Tap a name to edit or use Edit to reorder. Up to 100 rules.")
            }
            Section("Priority order") {
                if policy.ordered.isEmpty {
                    EmptyPanel(symbol: "list.number", title: "No custom rules",
                               detail: "Combine sender, text and risk conditions to sort eligible messages.")
                }
                ForEach(policy.ordered) { rule in
                    HStack {
                        Button { draft = rule } label: {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(rule.name).font(.headline)
                                Text(rule.action.rawValue + " · " + rule.combination.rawValue)
                                    .font(.subheadline).foregroundStyle(.secondary)
                                if rule.enabled && !rule.warnings(in: policy).isEmpty {
                                    Label("Review warnings", systemImage: "exclamationmark.triangle").font(.caption)
                                }
                            }.frame(maxWidth: .infinity, alignment: .leading)
                        }.buttonStyle(.borderless)
                        Toggle("Enable " + rule.name, isOn: Binding(get: { rule.enabled }, set: { enabled in
                            var updated = rule
                            updated.enabled = enabled
                            policy.upsert(updated)
                        })).labelsHidden()
                    }
                }
                .onDelete { policy.ordered.remove(atOffsets: $0) }
                .onMove { policy.ordered.move(fromOffsets: $0, toOffset: $1) }
            }
        }
        .navigationTitle("Custom rules")
        .toolbar { EditButton() }
        .sheet(item: $draft) { rule in
            NavigationStack { RuleEditor(policy: $policy, rule: rule) }
        }
    }
}

private struct RuleEditor: View {
    @Binding var policy: Policy
    @State var rule: CustomRule
    @Environment(\.dismiss) private var dismiss

    private var trial: Policy {
        var copy = policy
        copy.upsert(rule)
        return copy
    }

    var body: some View {
        Form {
            Section {
                TextField("Rule name", text: $rule.name)
                Toggle("Enabled", isOn: $rule.enabled)
                Picker("Match", selection: $rule.combination) {
                    ForEach(Combination.allCases, id: \.self) { Text($0.rawValue) }
                }.pickerStyle(.segmented)
            }
            ForEach($rule.conditions) { $condition in
                ConditionEditor(condition: $condition) {
                    let id = condition.id
                    rule.conditions.removeAll { $0.id == id }
                }
            }
            Button("Add condition") { rule.conditions.append(Condition()) }
                .disabled(rule.conditions.count >= 12)
            Section {
                Picker("Action", selection: $rule.action) {
                    ForEach(RuleAction.allCases, id: \.self) { Text($0.rawValue) }
                }
            } header: { Text("Apple Messages") } footer: {
                Text("Allow and Protect both request normal delivery and stop later checks. iOS controls placement.")
            }
            let notes = rule.warnings(in: policy)
            if !notes.isEmpty {
                Section("Review") {
                    ForEach(notes.indices, id: \.self) { index in
                        Label(notes[index], systemImage: "exclamationmark.triangle")
                            .font(.subheadline)
                    }
                }
            }
            NavigationLink("Preview with this draft") {
                RulePreview(policy: trial)
            }.disabled(!rule.valid)
        }
        .navigationTitle("Rule details").navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") { policy.upsert(rule); dismiss() }.disabled(!rule.valid)
            }
        }
    }
}

private struct ConditionEditor: View {
    @Binding var condition: Condition
    let remove: () -> Void

    var body: some View {
        Section {
            Picker("Condition", selection: $condition.field) {
                ForEach(Field.allCases, id: \.self) { Text($0.rawValue) }
            }
            .onChange(of: condition.field) {
                switch condition.field {
                case .category: condition.value = MessageCategory.junk.rawValue
                case .spam, .phishing: condition.value = "75"
                default: condition.value = ""
                }
            }
            switch condition.field {
            case .category:
                Picker("Before rules", selection: $condition.value) {
                    ForEach(MessageCategory.allCases, id: \.self) { Text($0.rawValue).tag($0.rawValue) }
                }
            case .url:
                Text("Checks for misleading hosts, internationalized names, HTTP, numeric addresses and short links offline.").font(.footnote)
            case .spam, .phishing:
                TextField("At least 1–100", text: $condition.value).keyboardType(.numberPad)
                Text(condition.field == .spam ? "Estimated spam percent from a public SMS dataset. Results can vary." :
                        "Risk points from 0 to 100 based on link, urgency and account signals.")
                    .font(.footnote)
            default:
                TextField(condition.field.rawValue, text: $condition.value)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
                if condition.field == .domain || condition.field == .email {
                    Text("Requires an email-shaped sender. Use ASCII or punycode domains. No mailbox access.")
                        .font(.footnote)
                }
            }
            Button("Remove condition", role: .destructive, action: remove)
        }
    }
}

struct RulePreview: View {
    let policy: Policy
    @State private var sender = ""
    @State private var message = ""
    @State private var report: Filter.Report?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        Form {
            Section {
                TextField("Sample sender", text: $sender)
                TextField("Sample message", text: $message, axis: .vertical).lineLimit(3...8)
                Button("Check rules") {
                    report = Filter.evaluate(sender, message, policy)
                }.disabled(Normalize.text(message).isEmpty || Normalize.text(sender).isEmpty)
            } footer: {
                Text("Use fictional examples. Preview does not save messages, change rules or increment counts.")
            }
            .autocorrectionDisabled().textInputAutocapitalization(.never).privacySensitive()
            if let report, let facts = report.facts {
                Section("Final result") {
                    Text(report.decision.category.rawValue).font(.headline)
                    Text(report.decision.explanation)
                    LabeledContent("Base category", value: facts.category.rawValue)
                    LabeledContent("Estimated spam", value: facts.spam.map { "\($0)%" } ?? "Unavailable")
                    if let risk = report.decision.phishing { PhishingDetails(assessment: risk) }
                    Text("Model probability estimate and heuristic risk. Neither verifies safety.").font(.footnote)
                }
                Section("Matching custom rules in order") {
                    if report.matches.isEmpty { Text("No enabled rules matched.") }
                    ForEach(report.matches) { match in
                        LabeledContent(match.name, value: match.action.rawValue)
                    }
                    if Set(report.matches.map { $0.action.category }).count > 1 {
                        Label("Conflicting actions matched. Check priority.", systemImage: "exclamationmark.triangle")
                    }
                }
            }
        }
        .navigationTitle("Preview rules")
        .onChange(of: sender) { report = nil }
        .onChange(of: message) { report = nil }
        .onChange(of: policy) { report = nil }
        .onChange(of: phase) {
            if phase == .background { sender = ""; message = ""; report = nil }
        }
    }
}
