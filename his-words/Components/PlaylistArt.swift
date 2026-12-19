import SwiftUI

/// Soft warm light pooling in a dark field, with fine grain and a faint icon
/// watermark, standing in for the photo a collection has. Fills whatever frame
/// it's given.
struct PlaylistArt: View {
    let playlist: Playlist
    /// A bigger watermark, for the page header.
    var large = false

    private let deep = Color(red: 0.122, green: 0.114, blue: 0.102)
    private let glow = Color(red: 0.490, green: 0.416, blue: 0.271)

    var body: some View {
        GeometryReader { geo in
            let reach = max(geo.size.width, geo.size.height)
            ZStack {
                deep
                RadialGradient(
                    colors: [glow.opacity(0.95), .clear],
                    center: UnitPoint(x: 0.85, y: 0.1),
                    startRadius: 0,
                    endRadius: reach * 0.75
                )
                RadialGradient(
                    colors: [glow.opacity(0.45), .clear],
                    center: UnitPoint(x: 0.05, y: 0.95),
                    startRadius: 0,
                    endRadius: reach * 0.6
                )
                RadialGradient(
                    colors: [Color.mutedGold.opacity(0.18), .clear],
                    center: UnitPoint(x: 0.55, y: 0.45),
                    startRadius: 0,
                    endRadius: reach * 0.35
                )
                Image(systemName: Playlist.icon)
                    .font(.system(size: large ? 120 : 72, weight: .light))
                    .foregroundStyle(Color.mutedGold.opacity(0.10))
                    .position(x: geo.size.width * 0.82, y: geo.size.height * 0.34)
                Grain(seed: playlist.id.uuidString)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

/// Fine film grain, so flat colour reads as a surface rather than a fill.
/// Seeded per playlist, so it looks the same on every launch.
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
