import SwiftUI

struct RootView: View {
    @AppStorage(AppSettings.onboardedKey) private var onboarded = false

    var body: some View {
        CameraHomeView()
            .tint(Color.brand)
            .preferredColorScheme(.dark)
            .fullScreenCover(isPresented: Binding(get: { !onboarded }, set: { _ in })) {
                OnboardingView()
                    .tint(Color.brand)
                    .preferredColorScheme(.dark)
            }
    }
}
