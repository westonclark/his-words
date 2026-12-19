import SwiftUI

struct Track: Identifiable, Codable, Hashable {
    let id: UUID
    let title: String
    /// Scripture reference shown under the title, e.g. "Romans 5:17".
    let verse: String?
    let category: Category
    let duration: TimeInterval
    let streamURL: String
    let isPremium: Bool
    let isLoop: Bool
    /// Names the affirmation itself, the same for every scene, narrator and
    /// perspective it was recorded in. Playlists save this. Nil for music and
    /// nature sounds.
    let affirmationID: String?
    /// The track's own cover, where it differs from the rest of its list.
    let imageName: String?

    init(id: UUID, title: String, verse: String? = nil, category: Category, duration: TimeInterval, streamURL: String, isPremium: Bool, isLoop: Bool = false, affirmationID: String? = nil, imageName: String? = nil) {
        self.id = id; self.title = title; self.verse = verse; self.category = category
        self.duration = duration; self.streamURL = streamURL
        self.isPremium = isPremium; self.isLoop = isLoop
        self.affirmationID = affirmationID
        self.imageName = imageName
    }

    enum Category: String, CaseIterable, Codable, Hashable {
        case rain, forest, ocean, wind, fire, affirmations

        var displayName: String {
            switch self {
            case .affirmations: return "Affirmations"
            default: return rawValue.capitalized
            }
        }

        var icon: String {
            switch self {
            case .rain:         return "cloud.rain.fill"
            case .forest:       return "leaf.fill"
            case .ocean:        return "water.waves"
            case .wind:         return "wind"
            case .fire:         return "flame.fill"
            case .affirmations: return "text.bubble.fill"
            }
        }

        var gradient: [Color] {
            switch self {
            case .rain:         return [Color(red: 0.18, green: 0.28, blue: 0.50), Color(red: 0.07, green: 0.11, blue: 0.28)]
            case .forest:       return [Color(red: 0.07, green: 0.28, blue: 0.14), Color(red: 0.04, green: 0.13, blue: 0.08)]
            case .ocean:        return [Color(red: 0.04, green: 0.20, blue: 0.42), Color(red: 0.02, green: 0.09, blue: 0.24)]
            case .wind:         return [Color(red: 0.24, green: 0.27, blue: 0.38), Color(red: 0.11, green: 0.13, blue: 0.22)]
            case .fire:         return [Color(red: 0.40, green: 0.17, blue: 0.04), Color(red: 0.22, green: 0.06, blue: 0.02)]
            case .affirmations: return [Color(red: 0.35, green: 0.22, blue: 0.52), Color(red: 0.18, green: 0.10, blue: 0.30)]
            }
        }
    }
}
