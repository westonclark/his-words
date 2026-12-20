import SwiftUI

/// One of the listener's playlists, laid out like a collection.
struct PlaylistView: View {
    let id: Playlist.ID

    @EnvironmentObject var audio: AudioPlayerService
    @EnvironmentObject var trial: TrialService
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var playlists: PlaylistStore
    @Environment(\.dismiss) private var dismiss
    @Environment(\.typeScale) private var scale

    @State private var showPlayer = false
    @State private var isAdding = false
    @State private var isEditing = false
    /// Set by the editor; acted on once its sheet has closed.
    @State private var shouldDelete = false

    var body: some View {
        if let playlist = playlists.playlist(id) {
            page(playlist)
        }
    }

    private func page(_ playlist: Playlist) -> some View {
        CollectionPage(
            title: playlist.name,
            icon: Playlist.icon,
            summary: playlist.summary,
            art: PlaylistArt(playlist: playlist, large: true),
            onPlayAll: playlist.affirmationIDs.isEmpty ? nil : {
                audio.repeatWholeList()
                startPlayback(PlaybackContext(source: .playlist(playlist.affirmationIDs)), at: 0)
            }
        ) {
            VStack(alignment: .leading, spacing: 0) {
                trackList(playlist)
                addRow
            }
        }
        .toolbar {
            ToolbarItem(placement: .navigationBarTrailing) {
                Button("Edit") { isEditing = true }
                    .foregroundColor(.creamWhite)
            }
        }
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView()
                .environmentObject(audio)
        }
        .sheet(isPresented: $isAdding) { AddAffirmationsView(playlistID: id) }
        .sheet(isPresented: $isEditing, onDismiss: {
            guard shouldDelete else { return }
            dismiss()
            playlists.delete(id)
        }) {
            PlaylistEditorView(playlist: playlist) { shouldDelete = true }
        }
    }

    private func trackList(_ playlist: Playlist) -> some View {
        let context = PlaybackContext(source: .playlist(playlist.affirmationIDs))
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

    private var addRow: some View {
        Button { isAdding = true } label: {
            HStack(spacing: 14) {
                Image(systemName: "plus")
                    .font(.system(size: 16 * scale, weight: .semibold))
                    .frame(width: 28 * scale)
                Text("Add Affirmations")
                    .font(.system(size: 16 * scale, weight: .semibold, design: .rounded))
                Spacer()
            }
            .foregroundColor(.mutedGold)
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func startPlayback(_ context: PlaybackContext, at index: Int) {
        guard trial.isSubscribed else {
            appState.showPaywall = true
            return
        }
        audio.start(context, startingAt: index)
        showPlayer = true
    }
}
