import SwiftUI

/// One track in a list: tap to play.
struct TrackRow: View {
    let number: Int
    let track: Track
    let isCurrent: Bool
    let isPlaying: Bool
    let onPlay: () -> Void
    @Environment(\.typeScale) private var scale

    var body: some View {
        Button(action: onPlay) { label }
            .buttonStyle(.plain)
    }

    private var label: some View {
        HStack(spacing: 14) {
            Group {
                if isCurrent {
                    Image(systemName: "waveform")
                        .symbolEffect(.variableColor.iterative, isActive: isPlaying)
                        .foregroundColor(.mutedGold)
                        .accessibilityLabel("Current track")
                } else {
                    Text("\(number)")
                        .monospacedDigit()
                        .foregroundColor(.creamWhite.opacity(0.65))
                }
            }
            .font(.system(size: 15 * scale, weight: .medium, design: .rounded))
            .frame(width: 28 * scale)

            VStack(alignment: .leading, spacing: 3) {
                Text(track.title)
                    .font(.system(size: 16 * scale, weight: .semibold, design: .rounded))
                    .foregroundColor(isCurrent ? .mutedGold : .creamWhite)
                if let verse = track.verse {
                    Text(verse)
                        .font(.system(size: 13 * scale, design: .rounded))
                        .foregroundColor(.creamWhite.opacity(0.65))
                }
            }
            .multilineTextAlignment(.leading)

            Spacer(minLength: 8)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12 * scale)
        .contentShape(Rectangle())
    }
}
