import SwiftUI

/// Saves one affirmation: tap a playlist to add it there or take it out.
struct AddToPlaylistView: View {
    let track: Track

    @EnvironmentObject var playlists: PlaylistStore
    @Environment(\.dismiss) private var dismiss
    @State private var isNaming = false

    var body: some View {
        PlaylistSheet(title: "Add to Playlist") {
            Section {
                Button { isNaming = true } label: {
                    Label("New Playlist", systemImage: "plus")
                        .foregroundColor(.mutedGold)
                }
            }

            if !playlists.playlists.isEmpty {
                Section {
                    ForEach(playlists.playlists) { playlist in
                        PickRow(
                            title: playlist.name,
                            detail: playlist.summary,
                            isPicked: track.affirmationID.map(playlist.affirmationIDs.contains) ?? false
                        ) {
                            guard let id = track.affirmationID else { return }
                            playlists.toggle(id, in: playlist.id)
                        }
                    }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .newPlaylistAlert(isPresented: $isNaming) { name in
            playlists.create(named: name, with: track.affirmationID)
            dismiss()
        }
    }
}

/// Fills a playlist: every affirmation, by collection, to tap in or out.
struct AddAffirmationsView: View {
    let playlistID: Playlist.ID

    @EnvironmentObject var playlists: PlaylistStore

    var body: some View {
        let picked = Set(playlists.playlist(playlistID)?.affirmationIDs ?? [])
        PlaylistSheet(title: "Add Affirmations") {
            ForEach(Topic.allCases.filter { $0.isAvailable && $0.hasVoiceOptions }) { topic in
                Section {
                    ForEach(Catalog.tracks(for: PlaybackContext(topic: topic))) { track in
                        if let id = track.affirmationID {
                            PickRow(title: track.title, detail: track.verse, isPicked: picked.contains(id)) {
                                playlists.toggle(id, in: playlistID)
                            }
                        }
                    }
                } header: {
                    Text(topic.name).textCase(nil)
                }
            }
        }
    }
}

/// Renames, reorders, removes from, or deletes a playlist.
struct PlaylistEditorView: View {
    let playlist: Playlist
    /// Called before closing when the listener confirms deleting it.
    let onDelete: () -> Void

    @EnvironmentObject var playlists: PlaylistStore
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var isConfirmingDelete = false

    private var tracks: [Track] {
        Catalog.tracks(for: PlaybackContext(source: .playlist(playlist.affirmationIDs)))
    }

    /// Applies a list edit to the affirmations as shown, so row positions match.
    private func reorder(_ change: (inout [String]) -> Void) {
        var ids = tracks.compactMap(\.affirmationID)
        change(&ids)
        playlists.update(playlist.id) { $0.affirmationIDs = ids }
    }

    var body: some View {
        PlaylistSheet(title: "Edit Playlist", isEditable: true) {
            Section {
                TextField("Name", text: $name)
                    .foregroundColor(.creamWhite)
                    .submitLabel(.done)
            }

            if !playlist.affirmationIDs.isEmpty {
                Section {
                    ForEach(tracks) { track in
                        Text(track.title)
                            .foregroundColor(.creamWhite)
                    }
                    .onMove { from, to in
                        reorder { $0.move(fromOffsets: from, toOffset: to) }
                    }
                    .onDelete { offsets in
                        reorder { $0.remove(atOffsets: offsets) }
                    }
                }
            }

            Section {
                Button("Delete Playlist", role: .destructive) { isConfirmingDelete = true }
                    .confirmationDialog("Delete “\(playlist.name)”?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                        Button("Delete Playlist", role: .destructive) {
                            onDelete()
                            dismiss()
                        }
                    }
            }
        }
        .onAppear { name = playlist.name }
        .onChange(of: name) { _, new in
            let trimmed = new.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed != playlist.name else { return }
            playlists.update(playlist.id) { $0.name = trimmed }
        }
    }
}

// MARK: – Shared pieces

/// The dark list sheet all of the above sit in. Changes save as they're made.
private struct PlaylistSheet<Content: View>: View {
    let title: String
    /// Shows drag handles and remove buttons on the rows that support them.
    var isEditable = false
    @ViewBuilder let content: Content
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                content
                    .listRowBackground(Color.charcoal)
            }
            // Set inside the stack, which otherwise resets it.
            .environment(\.editMode, .constant(isEditable ? .active : .inactive))
            .scrollContentBackground(.hidden)
            .background(Color.warmBlack)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .foregroundColor(.mutedGold)
                }
            }
        }
        .fontDesign(.rounded)
        .preferredColorScheme(.dark)
    }
}

private struct PickRow: View {
    let title: String
    let detail: String?
    let isPicked: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .foregroundColor(.creamWhite)
                    if let detail {
                        Text(detail)
                            .font(.footnote)
                            .foregroundColor(.creamWhite.opacity(0.65))
                    }
                }
                Spacer()
                Image(systemName: isPicked ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 20))
                    .foregroundColor(isPicked ? .mutedGold : .creamWhite.opacity(0.3))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isPicked ? .isSelected : [])
    }
}

extension View {
    /// Asks for a playlist name. A blank name creates nothing.
    func newPlaylistAlert(isPresented: Binding<Bool>, onCreate: @escaping (String) -> Void) -> some View {
        modifier(NewPlaylistAlert(isPresented: isPresented, onCreate: onCreate))
    }
}

private struct NewPlaylistAlert: ViewModifier {
    @Binding var isPresented: Bool
    let onCreate: (String) -> Void
    @State private var name = ""

    func body(content: Content) -> some View {
        content.alert("New Playlist", isPresented: $isPresented) {
            TextField("Name", text: $name)
            Button("Cancel", role: .cancel) { name = "" }
            Button("Create") {
                let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                name = ""
                if !trimmed.isEmpty { onCreate(trimmed) }
            }
        }
    }
}
