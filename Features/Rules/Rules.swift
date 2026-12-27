import SwiftUI

extension Policy {
    mutating func add(_ kind: Kind, _ raw: String) {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !value.isEmpty else { return }
        rules.removeAll { $0.value == value && ($0.kind == .phrase) == (kind == .phrase) }
        rules.insert(Rule(kind: kind, value: value), at: 0)
    }
}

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
                    Picker("Sensitivity", selection: $policy.sensitivity) {
                        Text("Gentle").tag(0)
                        Text("Balanced").tag(1)
                        Text("Strict").tag(2)
                    }.pickerStyle(.segmented)
                } header: { Text("Sensitivity") } footer: {
                    Text("Gentle flags fewer texts. Strict catches more potential junk and may flag legitimate messages.")
                }
                Section {
                    ForEach(Kind.allCases, id: \.self) { kind in
                        NavigationLink {
                            RuleList(policy: $policy, kind: kind)
                        } label: {
                            Label(kind.title, systemImage: kind.symbol)
                                .badge(policy.rules.filter { $0.kind == kind }.count)
                        }
                    }
                } header: { Text("Personal rules") } footer: {
                    Text("Sender rules take priority over phrases and scam checks. Blocking sends eligible texts to Junk.")
                }
                Section {
                    Picker("Promotions", selection: $policy.flagPromotions) {
                        Text("Follow sensitivity").tag(nil as Bool?)
                        Text("Always flag").tag(Optional(true))
                        Text("Use risk score").tag(Optional(false))
                    }
                } header: { Text("Categories") } footer: {
                    Text("By default, Strict flags recognized promotions automatically. Other levels assess them for risk. Suspicious requests for account details with a link are flagged at every level.")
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
    private var value: String { input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }

    var body: some View {
        Form {
            Section {
                TextField(kind == .phrase ? "Phrase to flag" : "Exact sender", text: $input)
                    .autocorrectionDisabled().textInputAutocapitalization(.never)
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
