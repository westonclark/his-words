import Foundation

/// The listener's playlists, saved on this device.
final class PlaylistStore: ObservableObject {
    @Published private(set) var playlists: [Playlist] {
        didSet { save() }
    }

    private static let key = "playlists"

    init() {
        playlists = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode([Playlist].self, from: $0) } ?? []
    }

    func playlist(_ id: Playlist.ID) -> Playlist? {
        playlists.first { $0.id == id }
    }

    @discardableResult
    func create(named name: String, with affirmationID: String? = nil) -> Playlist {
        let playlist = Playlist(id: UUID(), name: name, affirmationIDs: affirmationID.map { [$0] } ?? [])
        playlists.append(playlist)
        return playlist
    }

    /// Adds the affirmation at the end, or takes it out if it's already there.
    func toggle(_ affirmationID: String, in id: Playlist.ID) {
        update(id) { playlist in
            if let index = playlist.affirmationIDs.firstIndex(of: affirmationID) {
                playlist.affirmationIDs.remove(at: index)
            } else {
                playlist.affirmationIDs.append(affirmationID)
            }
        }
    }

    func update(_ id: Playlist.ID, _ change: (inout Playlist) -> Void) {
        guard let index = playlists.firstIndex(where: { $0.id == id }) else { return }
        change(&playlists[index])
    }

    func delete(_ id: Playlist.ID) {
        playlists.removeAll { $0.id == id }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(playlists) else { return }
        UserDefaults.standard.set(data, forKey: Self.key)
    }
}
