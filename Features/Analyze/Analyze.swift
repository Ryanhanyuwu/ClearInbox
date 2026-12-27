import SwiftUI
import SwiftData

struct Analyze: View {
    @Binding var policy: Policy
    @State private var sender = ""
    @State private var message = ""
    @State private var result: ClassificationEngine.Report?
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
                        .accessibilityLabel("Message to analyze")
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
                    }.accessibilityHint("Checks the entered text on your device without moving it.").disabled(request != nil || message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }.listRowInsets(EdgeInsets()).listRowBackground(Color.clear)

                Section("Assessment") {
                    if request != nil {
                        Working(title: "Checking on device…")
                    } else if let result {
                        AnalysisResult(report: result, message: message)
                        if !Normalize.sender(sender).isEmpty {
                            Button(result.decision.junk ? "Trust this sender" : "Block this sender") {
                                policy.add(result.decision.junk ? .trust : .block, sender)
                                feedback = true
                            }
                        }
                    } else if feedback {
                        Notice(symbol: "slider.horizontal.3", title: "Feedback applied",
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
                if let facts = result?.facts {
                    feedbackControls(facts)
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
                let report = await Task.detached(priority: .userInitiated) { [sender, message, policy] in
                    ClassificationEngine.evaluate(sender, message, policy)
                }.value
                guard !Task.isCancelled, id == request else { return }
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    result = report
                    request = nil
                }
                if counting { record(report.decision) }
            }
        }
    }

    private func feedbackControls(_ facts: Facts) -> some View {
        let topic = Topic.detect(facts)
        return Section {
            if policy.personalization.enabled {
                if let topic { LabeledContent("Category", value: topic.rawValue) }
                Button("This is spam") { vote(true, facts, topic) }
                Button("This is not spam") { vote(false, facts, topic) }
                if !facts.sender.isEmpty {
                    Button("Always allow this sender") {
                        policy.personalization.allowed.insert(facts.sender)
                        finishFeedback()
                    }.disabled(policy.personalization.allowed.contains(facts.sender))
                }
                if let topic {
                    Menu("Filter messages like this") {
                        Button("Send all matching messages to Junk · " + topic.rawValue) {
                            policy.personalization.choices[topic] = .filter
                            finishFeedback()
                        }
                    }
                } else {
                    Text("No supported promotional category detected. Use Rules for a specific match.")
                        .font(.footnote)
                }
            }
            NavigationLink("Personalization settings") {
                PersonalizationSettings(profile: $policy.personalization)
            }
        } header: { Text("Personal feedback") } footer: {
            Text(policy.personalization.enabled
                 ? "Votes save local counts by sender, sender email domain and category. Six net votes can begin adjusting sensitivity. Sender and category choices apply immediately after explicit rules and safety checks."
                 : "Enable personalization to give feedback. Check again after changing settings.")
        }
    }

    private func vote(_ spam: Bool, _ facts: Facts, _ topic: Topic?) {
        policy.personalization.vote(spam: spam, sender: facts.sender, topic: topic)
        finishFeedback()
    }

    private func finishFeedback() {
        feedback = true
        result = nil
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
