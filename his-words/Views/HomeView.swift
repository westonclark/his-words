import SwiftUI

struct HomeView: View {
    @EnvironmentObject var audio: AudioPlayerService
    @EnvironmentObject var trial: TrialService
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var storeKit: StoreKitManager
    @Environment(\.openURL) private var openURL
    @Environment(\.isRoomy) private var isRoomy
    @Environment(\.typeScale) private var scale
    @Environment(\.pageMargin) private var margin

    @EnvironmentObject var playlists: PlaylistStore

    @State private var showPlayer = false
    @State private var path = NavigationPath()
    @State private var isNamingPlaylist = false
    @State private var isShowingAccount = false

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                AppBackground()

                ScrollView(showsIndicators: false) {
                    VStack(alignment: .leading, spacing: isRoomy ? 44 : 32) {
                        header

                        featuredSection

                        ForEach(Topic.Section.allCases, id: \.self) { section in
                            topicSection(section)
                        }

                        playlistSection
                    }
                    .centredColumn(1000)
                    .padding(.bottom, audio.currentTrack != nil ? 100 : 32)
                }
            }
            .navigationDestination(for: Topic.self) { topic in
                CollectionView(topic: topic)
            }
            .navigationDestination(for: Playlist.ID.self) { id in
                PlaylistView(id: id)
            }
            .newPlaylistAlert(isPresented: $isNamingPlaylist) { name in
                path.append(playlists.create(named: name).id)
            }
        }
        .tint(.creamWhite)  // the Back button
        // Sits outside the stack so it stays put across pushes.
        .overlay(alignment: .bottom) {
            if audio.currentTrack != nil {
                VStack(spacing: 0) {
                    MiniPlayerView { showPlayer = true }
                    Color.clear.frame(height: 16)
                }
                // Content dissolves into the dark instead of being cut by an edge.
                .background {
                    LinearGradient(
                        stops: [
                            .init(color: .clear,                   location: 0.0),
                            .init(color: .warmBlack.opacity(0.72), location: 0.45),
                            .init(color: .warmBlack,               location: 1.0),
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                    .frame(height: 190)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .ignoresSafeArea(edges: .bottom)
                    .allowsHitTesting(false)
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.25), value: audio.currentTrack != nil)
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView()
                .environmentObject(audio)
        }
        .sheet(isPresented: $appState.showPaywall) {
            PaywallView()
                .environmentObject(trial)
                .environmentObject(appState)
                .environmentObject(storeKit)
        }
    }

    private var header: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("His Words")
                    .font(.system(size: 32 * scale, weight: .semibold, design: .serif))
                    .foregroundColor(.creamWhite)
                Text("Daily Biblical Affirmations")
                    .font(.system(size: 15 * scale, design: .rounded))
                    .foregroundColor(.mutedCream)
            }

            Spacer()

            if !trial.isSubscribed {
                Button {
                    appState.showPaywall = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 11 * scale, weight: .semibold))
                        Text("Get Premium")
                            .font(.system(size: 13 * scale, weight: .semibold, design: .rounded))
                    }
                    .foregroundColor(.warmBlack)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .background(Color.mutedGold)
                    .clipShape(Capsule())
                }
                .padding(.top, 8)
            } else {
                Button {
                    isShowingAccount = true
                } label: {
                    Image(systemName: "person")
                        .font(.system(size: 16 * scale, weight: .regular))
                        .foregroundColor(.mutedCream)
                        .frame(width: 40, height: 40)
                        .liquidGlass(in: Circle(), clear: true)
                        // Tap area stays 44pt; the circle sits flush with the
                        // cards' right edge.
                        .frame(width: 44, height: 44, alignment: .trailing)
                        .environment(\.colorScheme, .dark)
                }
                .accessibilityLabel("Account")
                .confirmationDialog("Account", isPresented: $isShowingAccount) {
                    Button("Subscription") {
                        if let url = URL(string: "https://apps.apple.com/account/subscriptions") {
                            openURL(url)
                        }
                    }
                }
                .padding(.top, -2)  // centres the circle on the "His Words" line
            }
        }
        .padding(.horizontal, margin)
        .padding(.top, isRoomy ? 28 : 8)
    }

    private var featuredSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionLabel("Featured")

            NavigationLink(value: Topic.featured) {
                FeaturedTopicCard(topic: .featured)
            }
            .buttonStyle(.plain)
            .padding(.horizontal, margin)
        }
    }

    /// The listener's own playlists, with a card to start another. Just a slim
    /// row until there is one.
    private var playlistSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionLabel("My Playlists")

            if playlists.playlists.isEmpty {
                Button { isNamingPlaylist = true } label: { NewPlaylistRow() }
                    .buttonStyle(.plain)
                    .padding(.horizontal, margin)
            } else {
                LazyVGrid(columns: columns(isRoomy ? 3 : 2), spacing: gridSpacing) {
                    ForEach(playlists.playlists) { playlist in
                        NavigationLink(value: playlist.id) {
                            PlaylistCard(playlist: playlist)
                        }
                        .buttonStyle(.plain)
                    }
                    Button { isNamingPlaylist = true } label: { NewPlaylistCard() }
                        .buttonStyle(.plain)
                }
                .padding(.horizontal, margin)
            }
        }
    }

    private var gridSpacing: CGFloat { isRoomy ? 18 : 12 }

    private func columns(_ count: Int) -> [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: isRoomy ? gridSpacing : nil), count: count)
    }

    /// One home screen section: its collections in a grid, in catalog order.
    private func topicSection(_ section: Topic.Section) -> some View {
        let topics = Topic.allCases.filter { $0.section == section }
        return VStack(alignment: .leading, spacing: 12) {
            sectionLabel(section.rawValue)

            if isRoomy {
                // Three across, or a wide pair. What's coming gets a slim row of
                // its own, so it doesn't push the rest down the page.
                let available = topics.filter(\.isAvailable)
                let coming = topics.filter { !$0.isAvailable }
                VStack(spacing: gridSpacing) {
                    if available.count == 2 {
                        topicGrid(available, columns: 2, aspectRatio: 1.5)
                    } else {
                        topicGrid(available, columns: 3)
                    }
                    if !coming.isEmpty {
                        topicGrid(coming, columns: 2, aspectRatio: 3.6)
                    }
                }
            } else {
                topicGrid(topics, columns: 2)
            }
        }
    }

    private func topicGrid(_ topics: [Topic], columns count: Int, aspectRatio: CGFloat = 1) -> some View {
        LazyVGrid(columns: columns(count), spacing: gridSpacing) {
            ForEach(topics) { topic in
                if topic.isAvailable {
                    NavigationLink(value: topic) {
                        TopicCard(topic: topic, aspectRatio: aspectRatio)
                    }
                    .buttonStyle(.plain)
                } else {
                    TopicCard(topic: topic, aspectRatio: aspectRatio)
                }
            }
        }
        .padding(.horizontal, margin)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13 * scale, weight: .semibold, design: .rounded))
            .foregroundColor(.mutedCream)
            .tracking(1.5)
            .textCase(.uppercase)
            .padding(.horizontal, margin)
    }
}

// MARK: – Cards

private struct FeaturedTopicCard: View {
    let topic: Topic
    @Environment(\.isRoomy) private var isRoomy
    @Environment(\.typeScale) private var scale

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            TopicArt(topic: topic)
                .frame(height: isRoomy ? 340 : 200)
                .overlay(
                    LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
                )
                .clipShape(RoundedRectangle(cornerRadius: 20))

            VStack(alignment: .leading, spacing: 4) {
                Text(topic.name)
                    .font(.system(size: isRoomy ? 36 : 24, weight: .semibold, design: .serif))
                    .foregroundColor(.creamWhite)
                Text(topic.subtitle)
                    .font(.system(size: 14 * scale, design: .rounded))
                    .foregroundColor(.creamWhite.opacity(0.75))
            }
            .padding(isRoomy ? 28 : 20)
        }
    }
}

private struct TopicCard: View {
    let topic: Topic
    var aspectRatio: CGFloat = 1
    @Environment(\.typeScale) private var scale

    var body: some View {
        Color.clear
            .aspectRatio(aspectRatio, contentMode: .fit)
            .overlay { TopicArt(topic: topic, showsIcon: aspectRatio < 2) }
            .overlay(
                LinearGradient(colors: [.clear, .black.opacity(0.75)], startPoint: .top, endPoint: .bottom)
            )
            .overlay(alignment: .topTrailing) {
                if !topic.isAvailable {
                    Text("Coming Soon")
                        .font(.system(size: 9 * scale, weight: .bold, design: .rounded))
                        .foregroundColor(.mutedGold)
                        .tracking(1.1)
                        .textCase(.uppercase)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 4)
                        .background(Color.black.opacity(0.45))
                        .clipShape(Capsule())
                        .padding(10)
                }
            }
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(topic.name)
                        .font(.system(size: 15 * scale, weight: .semibold, design: .rounded))
                        .foregroundColor(.creamWhite)
                        .lineLimit(2)
                        .minimumScaleFactor(0.8)  // long names on small phones
                    // Smaller than the name so the series fits on one line.
                    if let series = topic.series {
                        Text(series)
                            .font(.system(size: 12 * scale, weight: .semibold, design: .rounded))
                            .foregroundColor(.creamWhite.opacity(0.75))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                }
                .padding(14)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .opacity(topic.isAvailable ? 1 : 0.55)
    }
}

private struct PlaylistCard: View {
    let playlist: Playlist
    @Environment(\.typeScale) private var scale

    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay { PlaylistArt(playlist: playlist) }
            .overlay(
                LinearGradient(colors: [.clear, .black.opacity(0.4)], startPoint: .center, endPoint: .bottom)
            )
            .overlay(alignment: .bottomLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(playlist.name)
                        .font(.system(size: 15 * scale, weight: .semibold, design: .rounded))
                        .foregroundColor(.creamWhite)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(playlist.summary)
                        .font(.system(size: 12 * scale, weight: .semibold, design: .rounded))
                        .foregroundColor(.creamWhite.opacity(0.75))
                }
                .padding(14)
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }
}

private struct NewPlaylistCard: View {
    @Environment(\.typeScale) private var scale

    var body: some View {
        Color.creamWhite.opacity(0.04)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                VStack(spacing: 10) {
                    Image(systemName: "plus")
                        .font(.system(size: 24 * scale, weight: .light))
                        .foregroundColor(.mutedGold)
                    Text("New Playlist")
                        .font(.system(size: 14 * scale, weight: .semibold, design: .rounded))
                        .foregroundColor(.creamWhite.opacity(0.75))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .strokeBorder(Color.creamWhite.opacity(0.12), lineWidth: 1)
            )
            .contentShape(Rectangle())
    }
}

private struct NewPlaylistRow: View {
    @Environment(\.typeScale) private var scale

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "plus")
                .font(.system(size: 18 * scale, weight: .medium))
                .foregroundColor(.mutedGold)
            VStack(alignment: .leading, spacing: 2) {
                Text("New Playlist")
                    .font(.system(size: 15 * scale, weight: .semibold, design: .rounded))
                    .foregroundColor(.creamWhite)
                Text("Gather your favorite affirmations")
                    .font(.system(size: 13 * scale, design: .rounded))
                    .foregroundColor(.creamWhite.opacity(0.65))
            }
            Spacer()
        }
        .padding(16)
        .background(Color.creamWhite.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .overlay(
            RoundedRectangle(cornerRadius: 16)
                .strokeBorder(Color.creamWhite.opacity(0.12), lineWidth: 1)
        )
        .contentShape(Rectangle())
    }
}
