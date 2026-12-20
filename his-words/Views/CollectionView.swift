import SwiftUI

/// A collection's page: its tracks, ready to play. The ambience, narrator and
/// perspective are chosen in the player and remembered, so nothing needs
/// choosing here.
///
/// Nature sounds are single loops with no track list: their page lists the
/// sounds, each playing straight away. The piano albums share one list, each
/// track playing over its album's art.
struct CollectionView: View {
    let topic: Topic

    @EnvironmentObject var audio: AudioPlayerService
    @EnvironmentObject var trial: TrialService
    @EnvironmentObject var appState: AppState

    @Environment(\.isRoomy) private var isRoomy
    @Environment(\.typeScale) private var scale

    @State private var showPlayer = false

    var body: some View {
        CollectionPage(
            title: topic.name,
            series: topic.series,
            icon: topic.icon,
            summary: summaryText,
            art: TopicArt(topic: topic),
            onPlayAll: playAll
        ) {
            if topic.hasVoiceOptions {
                trackList
            } else if topic == .piano {
                pianoTrackList
            } else {
                ambienceList
            }
        }
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView()
                .environmentObject(audio)
        }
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

            if isRoomy {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible())], spacing: 18) {
                    ForEach(Ambience.allCases) { ambience in
                        Button {
                            startPlayback(ambience)
                        } label: {
                            AmbienceCard(ambience: ambience)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 20)
            } else {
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
    }


    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12 * scale, weight: .semibold, design: .rounded))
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
                TrackRow(
                    number: index + 1,
                    track: track,
                    isCurrent: isCurrent,
                    isPlaying: isCurrent && audio.isPlaying
                ) {
                    startPlayback(context, at: index)
                }
            }
        }
    }

    /// Every piano album in one list, each track naming its album.
    private var pianoTrackList: some View {
        let tracks = Catalog.pianoTracks
        return LazyVStack(spacing: 0) {
            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                let isCurrent = audio.currentTrack?.id == track.id
                TrackRow(
                    number: index + 1,
                    track: track,
                    isCurrent: isCurrent,
                    isPlaying: isCurrent && audio.isPlaying
                ) {
                    startPiano(at: index)
                }
            }
        }
    }

    // MARK: – Playback

    /// Nil for the nature sounds, which each loop on their own.
    private var playAll: (() -> Void)? {
        if topic.hasVoiceOptions {
            return {
                audio.repeatWholeList()
                startPlayback(PlaybackContext(topic: topic))
            }
        }
        if topic == .piano {
            return {
                audio.repeatWholeList()
                startPiano(at: 0)
            }
        }
        return nil
    }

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

    private func startPiano(at index: Int) {
        guard trial.isSubscribed else {
            appState.showPaywall = true
            return
        }
        audio.startPiano(at: index)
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

/// The same sound as a photo card, where there's room for one.
private struct AmbienceCard: View {
    let ambience: Ambience

    var body: some View {
        Color.clear
            .aspectRatio(1.25, contentMode: .fit)
            .overlay {
                Image(ambience.imageName)
                    .resizable()
                    .scaledToFill()
                    .allowsHitTesting(false)
            }
            .overlay(
                LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
            )
            .overlay(alignment: .bottom) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(ambience.displayName)
                            .font(.system(size: 20, weight: .semibold, design: .rounded))
                            .foregroundColor(.creamWhite)
                        Text(ambience.soundDescription)
                            .font(.system(size: 15, design: .rounded))
                            .foregroundColor(.creamWhite.opacity(0.75))
                    }
                    .multilineTextAlignment(.leading)
                    Spacer(minLength: 8)
                    Image(systemName: "play.circle.fill")
                        .font(.system(size: 34))
                        .foregroundColor(.mutedGold)
                }
                .padding(18)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
    }
}
