import SwiftUI

/// The player's silent mode: each affirmation as text to say aloud, one to a
/// page. Swiping moves through the list, as the player's skip buttons do.
struct GuidedView: View {
    @EnvironmentObject var audio: AudioPlayerService

    var body: some View {
        TabView(selection: Binding(get: { audio.currentIndex }, set: { audio.showGuided(at: $0) })) {
            ForEach(Array(audio.currentPlaylist.enumerated()), id: \.offset) { index, track in
                if let declaration = GuidedDeclaration.for(track) {
                    GuidedPage(declaration: declaration)
                        .tag(index)
                }
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        // Nothing is playing to keep the screen on while they read.
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
    }
}

/// Centred when it fits, scrolling when it doesn't.
private struct GuidedPage: View {
    let declaration: GuidedDeclaration
    @Environment(\.isRoomy) private var isRoomy

    var body: some View {
        GeometryReader { geo in
            ScrollView(showsIndicators: false) {
                VStack(spacing: isRoomy ? 44 : 32) {
                    paragraphs(declaration.statement, spacing: 20)
                        .font(.system(size: isRoomy ? 38 : 25, weight: .semibold, design: .serif))

                    VStack(spacing: 14) {
                        if let verse = declaration.verse {
                            paragraphs("“\(verse)”", spacing: 14)
                        }
                        Text(declaration.verse == nil ? declaration.reference : "\(declaration.reference) NKJV")
                            .fontWeight(.semibold)
                    }
                    .font(.system(size: isRoomy ? 23 : 17, weight: .medium, design: .rounded))
                    .foregroundColor(Color(white: 0.75))
                }
                .foregroundColor(.white)
                // Lifts the words off the bright band at the horizon.
                .shadow(color: .black.opacity(0.5), radius: 6)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 28)
                .padding(.vertical, 28)
                .frame(maxWidth: 780)  // a readable line on iPad
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            // Long passages dissolve at the edges instead of being cut off.
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: 0.05),
                        .init(color: .black, location: 0.93),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
        }
    }

    private func paragraphs(_ text: String, spacing: CGFloat) -> some View {
        VStack(spacing: spacing) {
            ForEach(Array(text.split(separator: "\n").enumerated()), id: \.offset) { _, paragraph in
                Text(paragraph)
                    .lineSpacing(4)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}
