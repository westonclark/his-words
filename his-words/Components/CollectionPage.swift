import SwiftUI

/// The page shared by collections and playlists: art behind a title
/// that scrolls away, over a list on the dark ground.
struct CollectionPage<Art: View, Content: View>: View {
    let title: String
    var series: String?
    let icon: String
    let summary: String
    let art: Art
    /// Starts the list from the top. Nil hides the button.
    var onPlayAll: (() -> Void)?
    @ViewBuilder let content: Content

    @EnvironmentObject private var audio: AudioPlayerService
    @Environment(\.dismiss) private var dismiss

    /// 0 with the title at rest, 1 once it has scrolled about 80pt up. Fades in
    /// the dark band behind the Back button as the header art leaves.
    @State private var scrollProgress: CGFloat = 0
    @State private var restingHeadingY: CGFloat?

    var body: some View {
        ZStack {
            AppBackground()

            ScrollView(showsIndicators: false) {
                VStack(alignment: .leading, spacing: 24) {
                    heading
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(alignment: .bottom) { headerArt }
                        .onGeometryChange(for: CGFloat.self) { proxy in
                            proxy.frame(in: .scrollView).minY
                        } action: { y in
                            let rest = restingHeadingY ?? y
                            restingHeadingY = rest
                            scrollProgress = min(max((rest - y) / 80, 0), 1)
                        }

                    content
                }
                .padding(.bottom, audio.currentTrack != nil ? 110 : 40)
            }
        }
        .overlay(alignment: .top) { topBand }
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button { dismiss() } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 16, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 17))
                    }
                    .foregroundColor(.creamWhite)
                }
            }
        }
    }

    // MARK: – Header

    /// The collection's art behind the title. It reaches up under the status
    /// bar and fades to nothing just below the title, so the list sits on the
    /// plain dark ground. Scrolls away with the title.
    private var headerArt: some View {
        Color.clear
            .frame(height: 380)
            .overlay { art }
            .overlay {
                // Keeps the title readable over bright skies.
                LinearGradient(
                    colors: [.black.opacity(0.15), .black.opacity(0.45)],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .clipped()
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.0),
                        .init(color: .black, location: 0.5),
                        .init(color: .clear, location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .offset(y: 24)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// Dark behind the status bar and Back button, with a long fade below them.
    /// Shown once the header art has scrolled off, so rows don't run under the button.
    private var topBand: some View {
        GeometryReader { proxy in
            let covered = proxy.safeAreaInsets.top
            let height = covered + 80
            // Eased rather than straight, so there's no visible edge.
            LinearGradient(
                stops: [
                    .init(color: .warmBlack,               location: 0),
                    .init(color: .warmBlack.opacity(0.96), location: max(covered - 16, 0) / height),
                    .init(color: .warmBlack.opacity(0.78), location: (covered + 12) / height),
                    .init(color: .warmBlack.opacity(0.4),  location: (covered + 38) / height),
                    .init(color: .warmBlack.opacity(0.12), location: (covered + 60) / height),
                    .init(color: .warmBlack.opacity(0),    location: 1),
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .frame(height: height)
            .offset(y: -covered)
        }
        .opacity(scrollProgress)
        .allowsHitTesting(false)
    }

    private var heading: some View {
        VStack(alignment: .leading, spacing: 10) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(size: 28, weight: .semibold, design: .serif))
                    .foregroundColor(.creamWhite)
                if let series {
                    Text(series)
                        .font(.system(size: 15, weight: .semibold, design: .rounded))
                        .foregroundColor(.creamWhite.opacity(0.75))
                }
            }

            HStack {
                summaryChip
                Spacer()
                if let onPlayAll { playAllButton(onPlayAll) }
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 72)
    }

    private func playAllButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "play.fill")
                    .font(.system(size: 10))
                Text("Play All")
                    .font(.system(size: 13, weight: .semibold, design: .rounded))
            }
            .foregroundColor(.warmBlack)
            .padding(.horizontal, 14)
            .padding(.vertical, 7)
            .background(Color.mutedGold)
            .clipShape(Capsule())
            // A full-size tap area around the small pill.
            .padding(.vertical, 7)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -7)
    }

    /// What the collection holds: a track count, or a continuous loop.
    private var summaryChip: some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.system(size: 11))
            Text(summary)
                .font(.system(size: 13, weight: .medium, design: .rounded))
        }
        .foregroundColor(.mutedGold)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Color.warmBlack.opacity(0.55))
        .clipShape(Capsule())
    }
}
