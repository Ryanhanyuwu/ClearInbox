import SwiftUI
import SwiftData

struct Analyze: View {
    @Binding var policy: Policy
    @State private var sender = ""
    @State private var message = ""
    @State private var result: Decision?
    @Query private var totals: [Totals]
    @Environment(\.modelContext) private var context

    var body: some View {
        NavigationStack {
            Form {
                Section("Manual check") {
                    TextField("Sender (optional)", text: $sender)
                    TextField("Paste a message", text: $message, axis: .vertical).lineLimit(4...10)
                    Button("Check on device") {
                        let decision = Filter.check(sender, message, policy)
                        result = decision
                        let counts = totals.first ?? Totals()
                        if totals.isEmpty { context.insert(counts) }
                        counts.checks += 1
                        if decision.junk { counts.flagged += 1 }
                    }.disabled(message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }.autocorrectionDisabled().textInputAutocapitalization(.never)
                if let result {
                    Section(result.junk ? "Likely junk" : "Not flagged") {
                        Text(result.explanation)
                        Text("A check can miss scams. Verify requests through a known channel.").font(.footnote)
                        if !sender.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            Button(result.junk ? "Trust this sender" : "Block this sender") {
                                policy.add(result.junk ? .trust : .block, sender)
                            }
                        }
                    }
                }
            }
            .navigationTitle("Analyze")
            .toolbar { Button("Clear") { message = ""; sender = ""; result = nil } }
            .onChange(of: message) { result = nil }
            .onChange(of: sender) { result = nil }
            .onChange(of: policy.rules) { result = nil }
            .onChange(of: policy.sensitivity) { result = nil }
        }
    }
}
