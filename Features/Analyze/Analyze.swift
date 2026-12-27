import SwiftUI
import SwiftData

struct Analyze: View {
    @Binding var policy: Policy
    @State private var sender = ""
    @State private var message = ""
    @State private var result: Decision?
    @State private var request: UUID?
    @State private var countFailed = false
    @State private var feedback = false
    private enum Field: Hashable { case sender, message }
    @FocusState private var editing: Field?
    @Query private var totals: [Totals]
    @AppStorage("countChecks") private var counting = true
    @AppStorage("clearOnExit") private var clearOnExit = false
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var phase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Sender (optional)", text: $sender).focused($editing, equals: .sender)
                    TextField("Type or paste a message", text: $message, axis: .vertical)
                        .lineLimit(4...10).focused($editing, equals: .message)
                } footer: {
                    Label("Checked on this device. ClearInbox never reads your clipboard automatically.",
                          systemImage: "lock.fill")
                }
                .privacySensitive()
                .autocorrectionDisabled().textInputAutocapitalization(.never)

                Section {
                    PrimaryAction(title: "Check message", symbol: "magnifyingglass") {
                        editing = nil
                        feedback = false
                        result = nil
                        request = UUID()
                    }.disabled(request != nil || message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)

                Section("Assessment") {
                    if request != nil {
                        Working(title: "Checking on device…")
                    } else if let result {
                        Notice(symbol: result.junk ? "exclamationmark.triangle.fill" : "info.circle",
                               title: result.category.rawValue,
                               detail: result.explanation, color: result.junk ? .orange : .teal)
                        if let prediction = result.prediction {
                            LabeledContent("Estimated spam", value: prediction.probability.formatted(.percent.precision(.fractionLength(1))))
                            Text("Model " + ModelDefaults.version + " · Before personal rules and phishing checks")
                                .font(.footnote).foregroundStyle(.secondary)
                        } else {
                            Text("Spam estimate unavailable. Only rules and safety checks apply.").font(.footnote)
                        }
                        if let assessment = result.phishing { PhishingDetails(assessment: assessment) }
                        Text("Checks can miss scams. Verify requests through a known channel.")
                            .font(.footnote).foregroundStyle(.secondary)
                        if !Normalize.sender(sender).isEmpty {
                            Button(result.junk ? "Trust this sender" : "Block this sender") {
                                policy.add(result.junk ? .trust : .block, sender)
                                feedback = true
                            }
                        }
                    } else if feedback {
                        Notice(symbol: "slider.horizontal.3", title: "Sender rule updated",
                               detail: "Check again to see the effect of your change.")
                    } else {
                        Notice(symbol: "text.magnifyingglass", title: "Ready to check",
                               detail: "See which words, links or personal rules affect the result.")
                    }
                    if countFailed {
                        Notice(symbol: "exclamationmark.circle", title: "Count couldn’t be saved",
                               detail: "Check available storage. Your assessment is still available.", color: .orange)
                    }
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Analyze")
            .toolbar { Button("Clear") { clear() }.disabled(message.isEmpty && sender.isEmpty) }
            .onChange(of: message) { invalidate() }
            .onChange(of: sender) { invalidate() }
            .onChange(of: policy) { request = nil; result = nil; countFailed = false }
            .onChange(of: phase) { if phase == .background && clearOnExit { clear() } }
            .task(id: request) {
                guard let id = request else { return }
                let decision = await Task.detached(priority: .userInitiated) { [sender, message, policy] in
                    Filter.check(sender, message, policy)
                }.value
                guard !Task.isCancelled, id == request else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    result = decision
                    request = nil
                }
                if counting { record(decision) }
            }
        }
    }

    private func record(_ decision: Decision) {
        let counts = totals.first ?? Totals()
        if totals.isEmpty { context.insert(counts) }
        counts.checks += 1
        if decision.junk { counts.flagged += 1 }
        do { try context.save() } catch { context.rollback(); countFailed = true }
    }

    private func invalidate() {
        result = nil
        request = nil
        countFailed = false
        feedback = false
    }

    private func clear() {
        sender = ""
        message = ""
        editing = nil
        invalidate()
    }
}
