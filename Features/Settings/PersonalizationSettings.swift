import SwiftUI

struct PersonalizationSettings: View {
    @Binding var profile: Personalization
    @State private var confirming = false

    var body: some View {
        Form {
            Section {
                Toggle("Use personalization", isOn: $profile.enabled)
            } footer: {
                Text("Only explicit feedback in Analyze teaches ClearInbox. Sender names or numbers, sender email domains, category choices and vote totals stay in local settings. No message text or links are saved. Turning this off pauses learning and use of these preferences.")
            }
            Section {
                ForEach(Topic.allCases, id: \.self) { topic in
                    Picker(topic.rawValue, selection: Binding(
                        get: { profile.choices[topic] ?? .automatic },
                        set: { profile.choices[topic] = $0 }
                    )) {
                        ForEach(TopicChoice.allCases, id: \.self) { choice in
                            Text(choice.rawValue).tag(choice)
                        }
                    }
                }
            } header: { Text("Message categories") } footer: {
                Text("Keep allows normal delivery. Filter routes to Junk. Automatic follows your usual settings and feedback. Explicit rules, high phishing risk and important updates take priority. English wording can be misread.")
            }.disabled(!profile.enabled)
            if !profile.allowed.isEmpty {
                Section("Personally allowed senders") {
                    ForEach(profile.allowed.sorted(), id: \.self) { sender in
                        Text(sender).privacySensitive().swipeActions {
                            Button("Remove", role: .destructive) { _ = profile.allowed.remove(sender) }
                        }
                    }
                }
            }
            Button("Reset personalization", role: .destructive) { confirming = true }
                .confirmationDialog("Erase all personal choices, allowed senders and learned feedback? Separate rules and counts will remain.", isPresented: $confirming, titleVisibility: .visible) {
                    Button("Erase and turn off", role: .destructive) { profile = Personalization() }
                }
        }.navigationTitle("Personalization")
    }
}
