import SwiftUI

final class AppState: ObservableObject {
    @Published var isOnboardingComplete: Bool
    @Published var showPaywall = false
    /// Set once the launch-time paywall has been shown (or skipped for a
    /// subscriber) so it appears once per launch, not on every HomeView appear.
    var hasPresentedLaunchPaywall = false

    init() {
        isOnboardingComplete = UserDefaults.standard.bool(forKey: "onboardingComplete")
    }

    func completeOnboarding() {
        isOnboardingComplete = true
        UserDefaults.standard.set(true, forKey: "onboardingComplete")
    }
}
