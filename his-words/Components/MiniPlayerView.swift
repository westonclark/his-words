import SwiftUI

struct MiniPlayerView: View {
    @EnvironmentObject var audio: AudioPlayerService
    let onTap: () -> Void
    @Environment(\.typeScale) private var scale

    var body: some View {
        if let track = audio.currentTrack {
            Button(action: onTap) {
                HStack(spacing: 14) {
                    ZStack {
                        Circle()
                            .fill(LinearGradient(
                                colors: track.category.gradient,
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            ))
                            .frame(width: 44, height: 44)
                        if let imageName = audio.currentPlaylistImageName,
                           let uiImage = UIImage(named: imageName) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 44, height: 44)
                                .clipShape(Circle())
                        } else {
                            Image(systemName: track.category.icon)
                                .foregroundColor(.creamWhite.opacity(0.85))
                                .font(.system(size: 16 * scale))
                        }
                        // Now-playing mark: moving while it plays, still when paused.
                        Circle()
                            .fill(.black.opacity(0.4))
                            .frame(width: 44, height: 44)
                        Image(systemName: "waveform")
                            .foregroundColor(.creamWhite.opacity(0.9))
                            .font(.system(size: 16 * scale, weight: .medium))
                            .symbolEffect(.variableColor.iterative, isActive: audio.isPlaying)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.title)
                            .font(.system(size: 14 * scale, weight: .semibold, design: .rounded))
                            .foregroundColor(.creamWhite)
                        Text(track.verse ?? track.category.displayName)
                            .font(.system(size: 12 * scale, design: .rounded))
                            .foregroundColor(.mutedCream)
                    }

                    Spacer()

                    Button {
                        audio.togglePlayPause()
                    } label: {
                        Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                            .foregroundColor(.creamWhite)
                            .font(.system(size: 20 * scale))
                            .frame(width: 44, height: 44)
                    }
                }
                .padding(.leading, 8)
                .padding(.trailing, 10)
                .padding(.vertical, 8)
                .liquidGlass(in: Capsule())
                .environment(\.colorScheme, .dark)
                .padding(.horizontal, 12)
                .centredColumn(600)
            }
            .buttonStyle(.plain)
        }
    }
}
