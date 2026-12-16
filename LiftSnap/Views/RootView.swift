import SwiftUI

struct RootView: View {
    @AppStorage(AppSettings.onboardedKey) private var onboarded = false

    var body: some View {
        TabView {
            HomeView()
                .tabItem { Label("Today", systemImage: "figure.strengthtraining.traditional") }
            HistoryView()
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }
            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
        .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { _ in })) {
            OnboardingView()
        }
    }
}
