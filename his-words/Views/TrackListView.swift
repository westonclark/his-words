import SwiftUI

/// Navigation value for a topic's track list over a chosen ambience.
struct TrackListRoute: Hashable {
    let topic: Topic
    let ambience: Ambience
}

/// Step three of the flow: an overview of every track in the topic. Tapping a
/// track starts there and continues through the rest.
struct TrackListView: View {
    let topic: Topic
    let ambience: Ambience

    @EnvironmentObject var audio: AudioPlayerService
    @EnvironmentObject var trial: TrialService
    @EnvironmentObject var appState: AppState

    @State private var showPlayer = false

    /// 0 with the title at rest, 1 once it has scrolled about 80pt up. Fades in
    /// the dark band behind the Back button as the header photo leaves.
    @State private var scrollProgress: CGFloat = 0
    @State private var restingHeadingY: CGFloat?

    /// Built fresh on each render so the list follows the remembered voice and
    /// person, including when they're changed in the player.
    private var context: PlaybackContext {
        PlaybackContext(topic: topic, ambience: ambience)
    }

    var body: some View {
        let tracks = Catalog.tracks(for: context)

        ZStack {
            AppBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    heading(trackCount: tracks.count)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(alignment: .bottom) { headerPhoto }
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.frame(in: .scrollView).minY
                        } action: { y in
                            let rest = restingHeadingY ?? y
                            restingHeadingY = rest
                            scrollProgress = min(max((rest - y) / 80, 0), 1)
                        }
                    trackList(tracks)
                }
                .padding(.bottom, audio.currentTrack != nil ? 110 : 40)
            }
        }
        .overlay(alignment: .top) { topBand }
        .appBackButton()
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView()
                .environmentObject(audio)
        }
    }

    // MARK: – Subviews

    /// The ambience photo behind the title. It reaches up under the status bar
    /// and fades to nothing just below the title, so the list sits on the plain
    /// dark ground. Scrolls away with the title.
    private var headerPhoto: some View {
        Color.clear
            .frame(height: 380)
            .overlay {
                Image(ambience.imageName)
                    .resizable()
                    .scaledToFill()
            }
            .overlay {
                // Keeps the title readable over bright skies.
                LinearGradient(
                    colors: [.black.opacity(0.15), .black.opacity(0.45)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .clipped()
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: .black, location: 0.5),
                        .init(color: .clear, location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .offset(y: 24)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// Solid behind the status bar and Back button, softening below them.
    /// Shown once the photo has scrolled off, so rows don't run under the button.
    private var topBand: some View {
        GeometryReader { proxy in
            let solid = proxy.safeAreaInsets.top
            LinearGradient(
                stops: [
                    .init(color: .warmBlack, location: 0),
                    .init(color: .warmBlack, location: solid / (solid + 24)),
                    .init(color: .warmBlack.opacity(0), location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: solid + 24)
            .offset(y: -solid)
        }
        .opacity(scrollProgress)
        .allowsHitTesting(false)
    }

    private func heading(trackCount: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(topic.title)
                .font(.system(size: 28, weight: .semibold, design: .serif))
                .foregroundColor(.creamWhite)

            HStack(spacing: 6) {
                Image(systemName: ambience.category.icon)
                    .font(.system(size: 11))
                Text("\(ambience.displayName) · \(trackCount) tracks")
                    .font(.system(size: 13, weight: .medium, design: .rounded))
            }
            .foregroundColor(.mutedGold)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.warmBlack.opacity(0.55))
            .clipShape(Capsule())
        }
        .padding(.horizontal, 20)
        .padding(.top, 72)
    }

    private func trackList(_ tracks: [Track]) -> some View {
        LazyVStack(spacing: 0) {
            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                let isCurrent = audio.currentTrack?.id == track.id
                Button {
                    startPlayback(at: index)
                } label: {
                    TrackRow(
                        number: index + 1,
                        track: track,
                        isCurrent: isCurrent,
                        isPlaying: isCurrent && audio.isPlaying
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: – Playback

    private func startPlayback(at index: Int) {
        guard trial.isSubscribed else {
            appState.showPaywall = true
            return
        }
        audio.start(context, startingAt: index)
        showPlayer = true
    }
}

// MARK: – Row

private struct TrackRow: View {
    let number: Int
    let track: Track
    let isCurrent: Bool
    let isPlaying: Bool

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if isCurrent {
                    Image(systemName: "waveform")
                        .symbolEffect(.variableColor.iterative, isActive: isPlaying)
                        .foregroundColor(.mutedGold)
                        .accessibilityLabel("Current track")
                } else {
                    Text("\(number)")
                        .monospacedDigit()
                        .foregroundColor(.creamWhite.opacity(0.65))
                }
            }
            .font(.system(size: 15, weight: .medium, design: .rounded))
            .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(isCurrent ? .mutedGold : .creamWhite)
                if let verse = track.verse {
                    Text(verse)
                        .font(.system(size: 13, design: .rounded))
                        .foregroundColor(.creamWhite.opacity(0.65))
                }
            }
            .multilineTextAlignment(.leading)

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}
