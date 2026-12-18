import SwiftUI

/// A collection's own colours. Photos are kept for the scenes in the player,
/// so a collection is told apart by colour instead.
struct CollectionPalette {
    /// The dark field the light sits in.
    let deep: Color
    /// The pooled light.
    let glow: Color
    /// The faint centre highlight and the icon watermark.
    let accent: Color

    static let playlist = CollectionPalette(deep: Color(hex: 0x1F1D1A), glow: Color(hex: 0x7D6A45), accent: .mutedGold)

    static func of(_ topic: Topic) -> CollectionPalette {
        switch topic {
        case .biblicalAffirmations: return .init(deep: Color(hex: 0x141D33), glow: Color(hex: 0x3B5A92), accent: .mutedGold)
        case .childOfAKing:         return .init(deep: Color(hex: 0x24142E), glow: Color(hex: 0x7A4A93), accent: .mutedGold)
        case .paulsPrayers:         return .init(deep: Color(hex: 0x2E1416), glow: Color(hex: 0xA65A3A), accent: .mutedGold)
        case .healingFrequencies:   return .init(deep: Color(hex: 0x0F2A2B), glow: Color(hex: 0x3F8A78), accent: Color(hex: 0xCFE3D2))
        case .pianoNature432Vol1:   return .init(deep: Color(hex: 0x16261B), glow: Color(hex: 0x5F8A4C), accent: Color(hex: 0xDCE6C8))
        case .pianoNature432Vol2:   return .init(deep: Color(hex: 0x1A1B33), glow: Color(hex: 0x6767A8), accent: Color(hex: 0xDAD8F0))
        case .pianoOcean444:        return .init(deep: Color(hex: 0x10242E), glow: Color(hex: 0x3C7E93), accent: Color(hex: 0xD3E6EC))
        case .proverbs:             return .init(deep: Color(hex: 0x2A2114), glow: Color(hex: 0x8C6A38), accent: .mutedGold)
        case .confidence:           return .init(deep: Color(hex: 0x2E1A12), glow: Color(hex: 0xA2532C), accent: .mutedGold)
        }
    }
}

private extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

/// Soft coloured light pooling in a dark field, with fine grain and the
/// collection's icon as a faint watermark. Fills whatever frame it's given.
struct CollectionArt: View {
    let palette: CollectionPalette
    let icon: String
    /// Picks the grain pattern.
    let seed: String
    /// A bigger watermark, for the featured card and the page header.
    let large: Bool

    init(topic: Topic, large: Bool = false) {
        palette = .of(topic)
        icon = topic.icon
        seed = topic.rawValue
        self.large = large
    }

    init(playlist: Playlist, large: Bool = false) {
        palette = .playlist
        icon = Playlist.icon
        seed = playlist.id.uuidString
        self.large = large
    }

    var body: some View {
        GeometryReader { geo in
            let reach = max(geo.size.width, geo.size.height)
            ZStack {
                palette.deep
                RadialGradient(
                    colors: [palette.glow.opacity(0.95), .clear],
                    center: UnitPoint(x: 0.85, y: 0.1),
                    startRadius: 0,
                    endRadius: reach * 0.75
                )
                RadialGradient(
                    colors: [palette.glow.opacity(0.45), .clear],
                    center: UnitPoint(x: 0.05, y: 0.95),
                    startRadius: 0,
                    endRadius: reach * 0.6
                )
                RadialGradient(
                    colors: [palette.accent.opacity(0.18), .clear],
                    center: UnitPoint(x: 0.55, y: 0.45),
                    startRadius: 0,
                    endRadius: reach * 0.35
                )
                Image(systemName: icon)
                    .font(.system(size: large ? 120 : 72, weight: .light))
                    .foregroundStyle(palette.accent.opacity(0.10))
                    .position(x: geo.size.width * 0.82, y: geo.size.height * 0.34)
                Grain(seed: seed)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Fine film grain, so flat colour reads as a surface rather than a fill.
/// Seeded per collection, so it looks the same on every launch.
private struct Grain: View {
    let seed: String

    var body: some View {
        Canvas { context, size in
            var rng = SeededGenerator(seed)
            let count = Int(size.width * size.height / 30)
            for _ in 0..<count {
                let x = CGFloat.random(in: 0..<size.width, using: &rng)
                let y = CGFloat.random(in: 0..<size.height, using: &rng)
                let isLight = Bool.random(using: &rng)
                context.fill(
                    Path(CGRect(x: x, y: y, width: 1, height: 1)),
                    with: .color(isLight ? .white.opacity(0.07) : .black.opacity(0.18))
                )
            }
        }
        .allowsHitTesting(false)
    }
}

/// xorshift, seeded from a string.
private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(_ seed: String) {
        state = seed.utf8.reduce(1469598103934665603) { ($0 ^ UInt64($1)) &* 1099511628211 }
        for _ in 0..<12 { _ = next() }
    }

    mutating func next() -> UInt64 {
        state ^= state << 13
        state ^= state >> 7
        state ^= state << 17
        return state
    }
}
