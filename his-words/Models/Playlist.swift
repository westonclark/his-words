import Foundation

/// A listener's own list of affirmations, drawn from any collection.
struct Playlist: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    /// `Track.affirmationID`s in playing order, without repeats.
    var affirmationIDs: [String]

    static let icon = "music.note.list"

    var summary: String {
        switch affirmationIDs.count {
        case 0:  return "Empty"
        case 1:  return "1 affirmation"
        default: return "\(affirmationIDs.count) affirmations"
        }
    }
}
