import SwiftUI

struct PlayerView: View {
    @EnvironmentObject var audio: AudioPlayerService
    @Environment(\.dismiss) private var dismiss
    @State private var dragOffset: CGFloat = 0
    @State private var showOptions = false
    @State private var trackToSave: Track?
    /// The scene photo, and the one it's replacing. On a change the new photo
    /// fades in over the old, which stays put underneath until covered.
    @State private var backgroundImageName: String?
    @State private var previousBackgroundImageName: String?
    @State private var backgroundFade: Double = 1

    private let dismissThreshold: CGFloat = 140

    var body: some View {
        ZStack {
            Color.warmBlack.ignoresSafeArea()

            if let imageName = backgroundImageName {
                if let previous = previousBackgroundImageName {
                    backgroundPhoto(previous)
                }
                backgroundPhoto(imageName)
                    .opacity(backgroundFade)
            } else {
                backgroundGradient
            }

            // Over the photo, not part of it, so it stays put through a crossfade.
            if backgroundImageName != nil {
                LinearGradient(
                    stops: [
                        .init(color: .black.opacity(0.15), location: 0),
                        .init(color: .black.opacity(0.5),  location: 0.5),
                        .init(color: .black.opacity(0.88), location: 1.0),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
            }

            VStack(spacing: 0) {
                VStack(spacing: 0) {
                    dragHandle

                    Spacer()

                    if let track = audio.currentTrack {
                        trackInfo(track: track)
                    }

                    Spacer()
                }
                .contentShape(Rectangle())
                .gesture(dismissDrag)

                if let context = audio.context, context.hasVoiceOptions {
                    playbackOptions(context: context)
                    HStack {
                        addButton
                        Spacer()
                        optionsToggle
                    }
                    .padding(.bottom, 4)
                }

                progressBar

                controls
                    .padding(.bottom, 48)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 24)
        }
        .offset(y: dragOffset)
        .animation(.interactiveSpring(), value: dragOffset)
        .sheet(item: $trackToSave) { AddToPlaylistView(track: $0) }
        .onAppear { backgroundImageName = audio.currentPlaylistImageName }
        .onChange(of: audio.currentPlaylistImageName) { old, new in
            previousBackgroundImageName = old
            backgroundImageName = new
            backgroundFade = 0
            // Next pass, so the swap above lands first and only the fade animates.
            DispatchQueue.main.async {
                withAnimation(.easeInOut(duration: 0.5)) { backgroundFade = 1 }
            }
        }
    }

    private func backgroundPhoto(_ imageName: String) -> some View {
        Image(imageName)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(minWidth: 0, maxWidth: .infinity)
            .scaleEffect(imageZoom(for: imageName), anchor: .top)
            .clipped() // Cuts off the horizontal overflow
            .ignoresSafeArea()
    }

    /// The nature album covers have title text baked into the bottom quarter.
    /// Zooming from the top edge pushes that part off screen.
    private func imageZoom(for imageName: String) -> CGFloat {
        imageName.hasPrefix("healing-album-nature") ? 1.4 : 1
    }

    // MARK: – Subviews

    private var backgroundGradient: some View {
        Group {
            if let track = audio.currentTrack {
                LinearGradient(
                    colors: [track.category.gradient[1], Color.warmBlack],
                    startPoint: .top,
                    endPoint: .bottom
                )
            } else {
                Color.warmBlack
            }
        }
        .ignoresSafeArea()
    }

    private var dragHandle: some View {
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 3)
                .fill(Color.creamWhite.opacity(0.25))
                .frame(width: 36, height: 5)
                .frame(maxWidth: .infinity)

            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundColor(.creamWhite.opacity(0.8))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Close player")
        }
        .padding(.vertical, 4)
    }

    // MARK: – Playback options

    /// Shows and hides the narrator, perspective and background choices just
    /// above it. Sits right above the progress bar either way.
    private var optionsToggle: some View {
        Button {
            withAnimation(.easeInOut(duration: 0.25)) { showOptions.toggle() }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(showOptions ? .mutedGold : .creamWhite.opacity(0.8))
                .frame(width: 44, height: 32)
                .contentShape(Rectangle())
        }
        .accessibilityLabel(showOptions ? "Hide options" : "Narrator, perspective and background")
    }

    /// Saves the current affirmation to a playlist.
    private var addButton: some View {
        Button {
            trackToSave = audio.currentTrack
        } label: {
            Image(systemName: "plus")
                .font(.system(size: 18, weight: .semibold))
                .foregroundColor(.creamWhite.opacity(0.8))
                .frame(width: 44, height: 32)
                .contentShape(Rectangle())
        }
        .accessibilityLabel("Add to a playlist")
    }

    /// Narrator and perspective toggles, then the backgrounds. Their space is
    /// kept while hidden so showing them is a fade, not a reshuffle. Each
    /// change restarts the current track.
    private func playbackOptions(context: PlaybackContext) -> some View {
        VStack(spacing: 28) {
            // Three equal spacers so the outer margins match the gap between the two.
            HStack(spacing: 0) {
                Spacer(minLength: 12)

                SegmentedToggle(
                    options: VoiceOption.allCases,
                    selection: context.voice,
                    label: \.label
                ) { audio.setVoice($0) }

                Spacer(minLength: 12)

                SegmentedToggle(
                    options: PersonOption.allCases,
                    selection: context.person,
                    label: \.label
                ) { audio.setPerson($0) }

                Spacer(minLength: 12)
            }
            .padding(.horizontal, -24)  // cancel the parent inset so margins measure from the screen edge

            ambiencePicker(selection: context.ambience)
        }
        .padding(.bottom, 12)
        .opacity(showOptions ? 1 : 0)
        .allowsHitTesting(showOptions)
        .accessibilityHidden(!showOptions)
    }

    /// The scenes as round photos; the chosen one ringed in gold with its name
    /// beneath.
    private func ambiencePicker(selection: Ambience) -> some View {
        VStack(spacing: 12) {
            HStack(spacing: 26) {
                ForEach(Ambience.allCases) { ambience in
                    let isSelected = ambience == selection
                    Button {
                        audio.setAmbience(ambience)
                    } label: {
                        Image(ambience.imageName)
                            .resizable()
                            .scaledToFill()
                            .frame(width: 44, height: 44)
                            .clipShape(Circle())
                            .opacity(isSelected ? 1 : 0.6)
                            .padding(3)
                            .overlay(
                                Circle().stroke(isSelected ? Color.mutedGold : Color.creamWhite.opacity(0.2), lineWidth: isSelected ? 2 : 1)
                            )
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(ambience.displayName)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }

            Text(selection.displayName)
                .font(.system(size: 12, weight: .medium, design: .rounded))
                .foregroundColor(.creamWhite.opacity(0.7))
                .contentTransition(.opacity)
                .accessibilityHidden(true)
        }
        .animation(.snappy(duration: 0.25), value: selection)
    }

    private var dismissDrag: some Gesture {
        DragGesture()
            .onChanged { value in
                dragOffset = max(0, value.translation.height)
            }
            .onEnded { value in
                if value.translation.height > dismissThreshold {
                    dismiss()
                } else {
                    dragOffset = 0
                }
            }
    }

    private func trackInfo(track: Track) -> some View {
        VStack(spacing: 8) {
            Text(track.title)
                .font(.system(size: 28, weight: .semibold, design: .serif))
                .foregroundColor(.creamWhite)
                .minimumScaleFactor(0.7)

            if let verse = track.verse {
                Text(verse)
                    .font(.system(size: 16, design: .rounded))
                    .foregroundColor(.creamWhite.opacity(0.72))
            }

            if audio.currentPlaylistTotalCount > 1 {
                Text("\(audio.currentIndex + 1) of \(audio.currentPlaylistTotalCount)")
                    .font(.system(size: 12, design: .rounded))
                    .foregroundColor(.creamWhite.opacity(0.45))
                    .padding(.top, 2)
            }
        }
        .multilineTextAlignment(.center)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var progressBar: some View {
        if audio.currentTrack?.isLoop == true {
            // A loop has no meaningful position to show — leave the slot empty
            // so the controls don't shift when a scrubber would have been here.
            Color.clear.frame(height: 12)
        } else {
            scrubber
        }
    }

    private var scrubber: some View {
        VStack(spacing: 6) {
            GeometryReader { geo in
                let duration = audio.playbackDuration
                let fraction = duration > 0
                    ? min(max(audio.playbackTime / duration, 0), 1)
                    : 0
                let filled = geo.size.width * CGFloat(fraction)

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.creamWhite.opacity(0.2))
                        .frame(height: 4)
                    Capsule()
                        .fill(Color.creamWhite.opacity(0.9))
                        .frame(width: filled, height: 4)
                    Circle()
                        .fill(Color.creamWhite)
                        .frame(width: 10, height: 10)
                        .offset(x: filled - 5)
                        .opacity(duration > 0 ? 1 : 0)
                }
                .frame(height: geo.size.height)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard duration > 0 else { return }
                            audio.beginScrub(to: seconds(at: value.location.x, width: geo.size.width, duration: duration))
                        }
                        .onEnded { value in
                            guard duration > 0 else { return }
                            audio.endScrub(to: seconds(at: value.location.x, width: geo.size.width, duration: duration))
                        }
                )
            }
            .frame(height: 22)

            HStack {
                Text(formatTime(audio.playbackTime))
                Spacer()
                Text(audio.playbackDuration > 0
                     ? "-" + formatTime(max(audio.playbackDuration - audio.playbackTime, 0))
                     : "--:--")
            }
            .font(.system(size: 12, design: .rounded))
            .foregroundColor(.creamWhite.opacity(0.55))
            .monospacedDigit()
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 12)
    }

    private func seconds(at x: CGFloat, width: CGFloat, duration: TimeInterval) -> TimeInterval {
        guard width > 0 else { return 0 }
        return duration * TimeInterval(min(max(x / width, 0), 1))
    }

    /// No close button — the sheet's own swipe-down handles dismissal.
    private var controls: some View {
        HStack {
            // Balances the loop button on the trailing edge so the transport
            // trio in the middle stays centered instead of drifting left.
            Color.clear.frame(width: 44, height: 44)

            Spacer()

            HStack(spacing: 40) {
                Button {
                    audio.previous()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 22))
                        .foregroundColor(hasMultipleTracks ? .creamWhite : .creamWhite.opacity(0.25))
                        .frame(width: 44, height: 44)
                }
                .disabled(!hasMultipleTracks)

                Button {
                    audio.togglePlayPause()
                } label: {
                    ZStack {
                        Circle()
                            .fill(Color.creamWhite)
                            .frame(width: 68, height: 68)
                        Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 26))
                            .foregroundColor(.warmBlack)
                            .offset(x: audio.isPlaying ? 0 : 2)
                    }
                }

                Button {
                    audio.next()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 22))
                        .foregroundColor(hasMultipleTracks ? .creamWhite : .creamWhite.opacity(0.25))
                        .frame(width: 44, height: 44)
                }
                .disabled(!hasMultipleTracks)
            }

            Spacer()

            Button {
                audio.cycleRepeatMode()
            } label: {
                Image(systemName: audio.repeatMode == .one ? "repeat.1" : "repeat")
                    .font(.system(size: 22))
                    .foregroundColor(audio.repeatMode == .off ? .creamWhite.opacity(0.45) : .mutedGold)
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel(repeatLabel)
            // An endless loop already repeats forever, so the choice doesn't apply.
            .opacity(audio.currentTrack?.isLoop == true ? 0 : 1)
            .disabled(audio.currentTrack?.isLoop == true)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
    }

    private var hasMultipleTracks: Bool { audio.currentPlaylist.count > 1 }

    private var repeatLabel: String {
        switch audio.repeatMode {
        case .off: return "Repeat off"
        case .all: return "Repeat all"
        case .one: return "Repeat one"
        }
    }

    private func formatTime(_ seconds: TimeInterval) -> String {
        let mins = Int(seconds) / 60
        let secs = Int(seconds) % 60
        return String(format: "%d:%02d", mins, secs)
    }
}

// MARK: – Segmented toggle

private struct SegmentedToggle<Option: Identifiable & Equatable>: View {
    let options: [Option]
    let selection: Option
    let label: KeyPath<Option, String>
    let onSelect: (Option) -> Void

    @Namespace private var indicator

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = option == selection
                Button {
                    onSelect(option)
                } label: {
                    Text(option[keyPath: label])
                        .font(.system(size: 12, weight: .medium, design: .rounded))
                        .foregroundColor(isSelected ? .creamWhite : .creamWhite.opacity(0.5))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background {
                            if isSelected {
                                Capsule()
                                    .fill(Color.creamWhite.opacity(0.16))
                                    .matchedGeometryEffect(id: "indicator", in: indicator)
                            }
                        }
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(Capsule().fill(.ultraThinMaterial))
        .environment(\.colorScheme, .dark)
        .overlay(Capsule().stroke(Color.creamWhite.opacity(0.1), lineWidth: 1))
        .animation(.snappy(duration: 0.25), value: selection)
    }
}
