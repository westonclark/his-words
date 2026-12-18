import SwiftUI
import FacebookCore

@main
struct his_wordsApp: App {
    @StateObject private var appState  = AppState()
    @StateObject private var audio     = AudioPlayerService()
    @StateObject private var trial     = TrialService()
    @StateObject private var downloads = DownloadService()
    @StateObject private var storeKit  = StoreKitManager()
    @StateObject private var playlists = PlaylistStore()

    init() {
        Settings.shared.isAutoLogAppEventsEnabled = true
        ApplicationDelegate.shared.initializeSDK()
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .environmentObject(audio)
                .environmentObject(trial)
                .environmentObject(downloads)
                .environmentObject(storeKit)
                .environmentObject(playlists)
                .onAppear {
                    audio.localURLProvider = { [downloads] track in
                        downloads.localURL(for: track)
                    }
                    audio.isPlaybackAllowed = { [trial] in
                        trial.isSubscribed
                    }
                    audio.onPlaybackBlocked = { [appState] in
                        appState.showPaywall = true
                    }
                    trial.observeSubscriptionStatus(from: storeKit)
                }
                .onOpenURL { url in
                    ApplicationDelegate.shared.application(
                        UIApplication.shared, open: url,
                        sourceApplication: nil, annotation: nil)
                }
                .preferredColorScheme(.dark)
        }
    }
}
