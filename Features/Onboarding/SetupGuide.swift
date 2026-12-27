import SwiftUI

struct Recovery: View {
    var body: some View {
        Notice(symbol: "arrow.uturn.backward", title: "Recover a message",
               detail: "In Messages, open Filters and look in Junk or Spam. Open the conversation and choose Not Junk or Not Spam if offered. You can also trust the sender in Rules for future checks.", color: .teal)
    }
}

struct SetupGuide: View {
    var welcome = false
    @AppStorage("completedWelcome") private var welcomed = false
    @AppStorage("confirmedSetup") private var confirmed = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Image(systemName: "checkmark.shield.fill")
                    .font(.system(size: 54)).foregroundStyle(.teal).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 8) {
                    Text(welcome ? "Welcome to ClearInbox" : "Set up text filtering")
                        .font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text("Spot unwanted promotions and possible scams on your iPhone. No account required.")
                        .foregroundStyle(.secondary)
                }
                Notice(symbol: "lock.fill", title: "What stays private",
                       detail: "The filter sees only eligible SMS and MMS from unknown senders that iOS sends it. ClearInbox can’t browse your inbox, screen iMessages or read other apps’ notifications. Manual checks use only what you enter.", color: .teal)
                Divider()
                Notice(symbol: "gearshape", title: "Enable in iPhone Settings",
                       detail: "Installation alone leaves filtering off. Open Settings → Apps → Messages (Settings → Messages on iOS 17). Enable Screen Unknown Senders or Filter Unknown Senders, then select ClearInbox under Text Message Filter or Unknown & Spam. Confirm the iOS prompt if shown.")
                Notice(symbol: "tray.full", title: "Where texts go", detail: "Messages may sort eligible texts into Junk, Promotions or Transactions. Uncertain texts follow normal delivery, which may include Unknown Senders.")
                Recovery()
                Group {
                    Toggle("I selected ClearInbox in Settings", isOn: $confirmed)
                    Text("Optional reminder only. ClearInbox cannot verify activation. You can skip setup and use Analyze now, then return through Settings → Integrations.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }.padding(24)
        }
        .safeAreaInset(edge: .bottom) {
            if welcome {
                PrimaryAction(title: "Continue to Home", symbol: "arrow.right") { welcomed = true }
                    .padding().background(.regularMaterial)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}
