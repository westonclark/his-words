import Foundation

/// The words for an affirmation, for the listener to read and say aloud.
struct GuidedDeclaration: Decodable {
    /// The "I am" statement.
    let statement: String
    /// The scripture behind it, where the collection quotes it in full.
    let verse: String?
    let reference: String

    /// The photo shown behind the words.
    static let imageName = "guided"

    static func `for`(_ track: Track) -> GuidedDeclaration? {
        track.affirmationID.flatMap { all[$0] }
    }

    /// Keyed by `Track.affirmationID`. Edit the wording in
    /// guided-declarations.json, where "\n" starts a new paragraph.
    private static let all: [String: GuidedDeclaration] = {
        guard let url = Bundle.main.url(forResource: "guided-declarations", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let all = try? JSONDecoder().decode([String: GuidedDeclaration].self, from: data)
        else {
            assertionFailure("guided-declarations.json is missing or malformed")
            return [:]
        }
        return all
    }()
}
