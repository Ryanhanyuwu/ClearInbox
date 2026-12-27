import SwiftUI
import SwiftData

@Model final class Totals {
    var checks = 0
    var flagged = 0
    init() {}
}

enum AppAppearance: String, CaseIterable {
    case system = "System", light = "Light", dark = "Dark"

    var scheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }
}

@main struct ClearInboxApp: App {
    @AppStorage("appearance") private var appearance = AppAppearance.system

    var body: some Scene {
        WindowGroup { InboxTabs().preferredColorScheme(appearance.scheme) }.modelContainer(for: Totals.self)
    }
}

enum InboxTab: Hashable {
    case home, activity, rules, analyze, settings
}

struct InboxTabs: View {
    @State private var policy = Policy.read()
    @State private var failed = false
    @State private var tab = InboxTab.home
    @AppStorage("completedWelcome") private var welcomed = false

    var body: some View {
        TabView(selection: $tab) {
            Home(tab: $tab, policy: policy)
                .tabItem { Label("Home", systemImage: "house") }.tag(InboxTab.home)
            Activity()
                .tabItem { Label("Activity", systemImage: "clock") }.tag(InboxTab.activity)
            Rules(policy: $policy)
                .tabItem { Label("Rules", systemImage: "slider.horizontal.3") }.tag(InboxTab.rules)
            Analyze(policy: $policy)
                .tabItem { Label("Analyze", systemImage: "magnifyingglass") }.tag(InboxTab.analyze)
            InboxSettings(profile: $policy.personalization)
                .tabItem { Label("Settings", systemImage: "gearshape") }.tag(InboxTab.settings)
        }
        .tint(.blue)
        .fullScreenCover(isPresented: Binding(get: { !welcomed }, set: { welcomed = !$0 })) {
            NavigationStack { SetupGuide(welcome: true) }
        }
        .onChange(of: policy) { save() }
        .alert("Rules couldn’t be saved", isPresented: $failed) {
            Button("Retry") { save() }
            Button("Dismiss", role: .cancel) {}
        } message: {
            Text("These changes apply only to manual checks this session. Messages will use the last saved rules. Check storage and App Group access.")
        }
    }

    private func save() {
        do { try policy.publish() } catch { failed = true }
    }
}
