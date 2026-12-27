import SwiftUI

extension Policy {
    mutating func add(_ kind: Kind, _ raw: String) {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !value.isEmpty else { return }
        rules.removeAll { $0.value == value && ($0.kind == .phrase) == (kind == .phrase) }
        rules.insert(Rule(kind: kind, value: value), at: 0)
    }
}

struct Rules: View {
    @Binding var policy: Policy
    @State private var kind = Kind.block
    @State private var input = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Sensitivity") {
                    Picker("Sensitivity", selection: $policy.sensitivity) {
                        Text("Gentle").tag(0)
                        Text("Balanced").tag(1)
                        Text("Strict").tag(2)
                    }.pickerStyle(.segmented)
                    Text("Strict also flags recognized promotions. Sender rules take priority over all other checks.").font(.footnote)
                }
                Section("New rule") {
                    Picker("Action", selection: $kind) {
                        ForEach(Kind.allCases, id: \.self) { Text($0.rawValue) }
                    }
                    TextField(kind == .phrase ? "Text to match" : "Exact sender including country code", text: $input)
                        .textInputAutocapitalization(.never).autocorrectionDisabled()
                    Button("Add rule") { policy.add(kind, input); input = "" }
                        .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Section("Personal rules • swipe to remove") {
                    ForEach(policy.rules, id: \.self) { rule in
                        LabeledContent(rule.kind.rawValue, value: rule.value)
                    }.onDelete { policy.rules.remove(atOffsets: $0) }
                }
            }.navigationTitle("Rules")
        }
    }
}
