import SwiftUI

/// A collection's page: its tracks, ready to play. The ambience, narrator and
/// perspective are chosen in the player and remembered, so nothing needs
/// choosing here.
///
/// Calming frequencies are single loops with no track list: their page lists
/// the nature sounds and piano albums, each playing straight away.
struct CollectionView: View {
    let topic: Topic

    @EnvironmentObject var audio: AudioPlayerService
    @EnvironmentObject var trial: TrialService
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) private var dismiss

    @State private var showPlayer = false

    /// 0 with the title at rest, 1 once it has scrolled about 80pt up. Fades in
    /// the dark band behind the Back button as the header photo leaves.
    @State private var scrollProgress: CGFloat = 0
    @State private var restingHeadingY: CGFloat?

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    heading
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(alignment: .bottom) { headerPhoto }
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.frame(in: .scrollView).minY
                        } action: { y in
                            let rest = restingHeadingY ?? y
                            restingHeadingY = rest
                            scrollProgress = min(max((rest - y) / 80, 0), 1)
                        }

                    if topic.hasVoiceOptions {
                        trackList
                    } else {
                        ambienceList
                        albumList
                    }
                }
                .padding(.bottom, audio.currentTrack != nil ? 110 : 40)
            }
        }
        .overlay(alignment: .top) { topBand }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { dismiss() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 17))
                    }
                    .foregroundColor(.creamWhite)
                }
            }
        }
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView()
                .environmentObject(audio)
        }
    }

    // MARK: – Header

    /// The photo behind the title. It reaches up under the status bar and
    /// fades to nothing just below the title, so the list sits on the plain
    /// dark ground. Scrolls away with the title.
    private var headerPhoto: some View {
        Color.clear
            .frame(height: 380)
            .overlay {
                if let imageName = topic.imageName {
                    Image(imageName)
                        .resizable()
                        .scaledToFill()
                }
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

    private var heading: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(topic.name)
                    .font(.system(size: 28, weight: .semibold, design: .serif))
                    .foregroundColor(.creamWhite)
                if let series = topic.series {
                    Text(series)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.creamWhite.opacity(0.75))
                }
            }

            summaryChip
        }
        .padding(.horizontal, 20)
        .padding(.top, 72)
    }

    /// What the collection holds: a track count, or a continuous loop.
    private var summaryChip: some View {
        HStack(spacing: 6) {
            Image(systemName: topic.icon)
                .font(.system(size: 11))
            Text(summaryText)
                .font(.system(size: 13, weight: .medium, design: .rounded))
        }
        .foregroundColor(.mutedGold)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.warmBlack.opacity(0.55))
        .clipShape(Capsule())
    }

    private var summaryText: String {
        let tracks = Catalog.tracks(for: PlaybackContext(topic: topic))
        if tracks.count == 1, tracks[0].isLoop { return "Endless Loop" }
        return tracks.count == 1 ? "1 track" : "\(tracks.count) tracks"
    }

    // MARK: – Sounds

    private var ambienceList: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionLabel("NATURE SOUNDS")

            ForEach(Ambience.allCases) { ambience in
                Button {
                    startPlayback(ambience)
                } label: {
                    AmbienceRow(ambience: ambience)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var albumList: some View {
        VStack(alignment: .leading, spacing: 0) {
            sectionLabel("PIANO ALBUMS")

            ForEach(HealingAlbum.all) { album in
                Button {
                    startPlayback(album)
                } label: {
                    AlbumRow(album: album)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .semibold, design: .rounded))
            .tracking(1.2)
            .foregroundColor(.mutedCream)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
    }

    // MARK: – Tracks

    /// Built fresh on each render from the remembered ambience, voice and
    /// person, so it follows changes made in the player.
    private var trackList: some View {
        let context = PlaybackContext(topic: topic)
        let tracks = Catalog.tracks(for: context)
        return LazyVStack(spacing: 0) {
            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                let isCurrent = audio.currentTrack?.id == track.id
                Button {
                    startPlayback(context, at: index)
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

    private func startPlayback(_ context: PlaybackContext, at index: Int = 0) {
        guard trial.isSubscribed else {
            appState.showPaywall = true
            return
        }
        audio.start(context, startingAt: index)
        showPlayer = true
    }

    private func startPlayback(_ ambience: Ambience) {
        startPlayback(PlaybackContext(topic: topic, ambience: ambience))
    }

    private func startPlayback(_ album: HealingAlbum) {
        guard trial.isSubscribed else {
            appState.showPaywall = true
            return
        }
        audio.start(album: album)
        showPlayer = true
    }
}

// MARK: – Rows

private struct AmbienceRow: View {
    let ambience: Ambience

    var body: some View {
        HStack(spacing: 14) {
            Image(ambience.imageName)
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 3) {
                Text(ambience.displayName)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(.creamWhite)
                Text(ambience.soundDescription)
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.creamWhite.opacity(0.65))
            }

            Spacer(minLength: 8)

            Image(systemName: "play.circle.fill")
                .font(.system(size: 24))
                .foregroundColor(.mutedGold.opacity(0.85))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

private struct AlbumRow: View {
    let album: HealingAlbum

    var body: some View {
        HStack(spacing: 14) {
            Image(album.imageName)
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: 10))

            VStack(alignment: .leading, spacing: 3) {
                Text(album.title)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundColor(.creamWhite)
                Text("\(album.recordings.count == 1 ? "1 track" : "\(album.recordings.count) tracks") · \(album.subtitle)")
                    .font(.system(size: 13, design: .rounded))
                    .foregroundColor(.creamWhite.opacity(0.65))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Image(systemName: "play.circle.fill")
                .font(.system(size: 24))
                .foregroundColor(.mutedGold.opacity(0.85))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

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
