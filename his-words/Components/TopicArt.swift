import SwiftUI

/// A collection's photo, or plain grey with its icon if it has none. Shared by
/// its home screen card and its page header, so the two always match. Fills
/// whatever frame it's given.
struct TopicArt: View {
    let topic: Topic
    /// Off for slim cards, where the icon would sit behind the name.
    var showsIcon = true

    var body: some View {
        Color.clear
            .overlay {
                if let imageName = topic.imageName {
                    Image(imageName)
                        .resizable()
                        .scaledToFill()
                        .scaleEffect(HealingAlbum.coverZoom(for: imageName), anchor: .top)
                        // Clipping only hides the overflow; it would still take
                        // taps meant for whatever is around the card.
                        .allowsHitTesting(false)
                } else {
                    LinearGradient(
                        colors: [.charcoal, .darkCharcoal],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    if showsIcon {
                        Image(systemName: topic.icon)
                            .font(.system(size: 34))
                            .foregroundColor(.creamWhite.opacity(0.22))
                    }
                }
            }
            .clipped()
            .contentShape(Rectangle())
            .accessibilityHidden(true)
    }
}
