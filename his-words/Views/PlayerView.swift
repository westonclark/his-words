import SwiftUI

/// Hear the affirmation, or read it and say it yourself.
private enum PlayerMode: String, CaseIterable, Identifiable {
    case listen = "Listen"
    case guided = "Read"

    var id: String { rawValue }
}

struct PlayerView: View {
    @EnvironmentObject var audio: AudioPlayerService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.isRoomy) private var isRoomy
    @Environment(\.typeScale) private var scale
    @State private var dragOffset: CGFloat = 0
    /// The affirmation being added to a playlist, while that sheet is open.
    @State private var trackToSave: Track?
    /// The scene photo, and the one it's replacing. On a change the new photo
    /// fades in over the old, which stays put underneath until covered.
    @State private var backgroundImageName: String?
    @State private var previousBackgroundImageName: String?
    @State private var backgroundFade: Double = 1

    private let dismissThreshold: CGFloat = 140
    private let controlsWidth: CGFloat = 640
    private var bottomInset: CGFloat { isRoomy ? 72 : 48 }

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

            // Reading needs more contrast than a title does.
            Color.black.opacity(audio.isGuided ? 0.5 : 0)
                .ignoresSafeArea()
                .animation(.easeInOut(duration: 0.5), value: audio.isGuided)

            VStack(spacing: 0) {
                // The drag sits behind the buttons: around them, it claimed any
                // tap where the finger slid a little.
                dragHandle
                    .background {
                        Color.clear
                            .contentShape(Rectangle())
                            .gesture(dismissDrag)
                    }

                // Stacked, so one fades out in place as the other fades in.
                ZStack {
                    if audio.isGuided {
                        guidedContent
                            .transition(.opacity)
                    } else {
                        listenContent
                            .transition(.opacity)
                    }
                }
                // Matches the background photo's crossfade.
                .animation(.easeInOut(duration: 0.5), value: audio.isGuided)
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

    private var listenContent: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                Spacer()

                if let track = audio.currentTrack {
                    trackInfo(track: track)
                }

                Spacer()
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .gesture(dismissDrag)

            if let context = audio.context, context.hasVoiceOptions {
                ScenePicker(selection: context.ambience) { audio.setAmbience($0) }
                    .padding(.bottom, 8)
                voiceOptions(context: context)
                    .centredColumn(controlsWidth)
            }

            progressBar
                .centredColumn(controlsWidth)

            controls
                .centredColumn(controlsWidth)
                .padding(.bottom, bottomInset)
        }
    }

    private var guidedContent: some View {
        VStack(spacing: 0) {
            GuidedView()
                .padding(.horizontal, -24)  // pages swipe from edge to edge

            guidedControls
                .centredColumn(controlsWidth)
                .padding(.bottom, bottomInset)
        }
    }

    private func backgroundPhoto(_ imageName: String) -> some View {
        // An overlay, so a photo taller than the screen (on iPad) can't stretch
        // the player and push its controls off the edges.
        Color.clear
            .overlay {
                Image(imageName)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .scaleEffect(HealingAlbum.coverZoom(for: imageName), anchor: .top)
            }
            .clipped()
            .ignoresSafeArea()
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
            Group {
                if let track = audio.currentTrack, GuidedDeclaration.for(track) != nil {
                    SegmentedToggle(
                        options: PlayerMode.allCases,
                        selection: audio.isGuided ? .guided : .listen,
                        label: \.rawValue
                    ) { audio.setGuided($0 == .guided) }
                } else {
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.creamWhite.opacity(0.25))
                        .frame(width: 36, height: 5)
                }
            }
            .frame(maxWidth: .infinity)

            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 18 * scale, weight: .semibold))
                    .foregroundColor(.creamWhite.opacity(0.8))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("Close player")

            // Only affirmations can be saved to a playlist.
            if let track = audio.currentTrack, track.affirmationID != nil {
                Button {
                    trackToSave = track
                } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 18 * scale, weight: .semibold))
                        .foregroundColor(.creamWhite.opacity(0.8))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Add to Playlist")
                .frame(maxWidth: .infinity, alignment: .trailing)
            }
        }
        .padding(.vertical, 4)
    }

    // MARK: – Playback options

    /// Narrator and perspective toggles side by side. Each change restarts the
    /// current track.
    private func voiceOptions(context: PlaybackContext) -> some View {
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
        .padding(.bottom, 16)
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
                .font(.system(size: isRoomy ? 46 : 28, weight: .semibold, design: .serif))
                .foregroundColor(.creamWhite)
                .minimumScaleFactor(0.7)

            if let verse = track.verse {
                Text(verse)
                    .font(.system(size: 16 * scale, design: .rounded))
                    .foregroundColor(.creamWhite.opacity(0.72))
            }

            if audio.currentPlaylistTotalCount > 1 {
                Text("\(audio.currentIndex + 1) of \(audio.currentPlaylistTotalCount)")
                    .font(.system(size: 12 * scale, design: .rounded))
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
            .font(.system(size: 12 * scale, design: .rounded))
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

            HStack(spacing: 40 * scale) {
                Button {
                    audio.previous()
                } label: {
                    Image(systemName: "backward.end.fill")
                        .font(.system(size: 22 * scale))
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
                            .frame(width: 68 * scale, height: 68 * scale)
                        Image(systemName: audio.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 26 * scale))
                            .foregroundColor(.warmBlack)
                            .offset(x: audio.isPlaying ? 0 : 2)
                    }
                }

                Button {
                    audio.next()
                } label: {
                    Image(systemName: "forward.end.fill")
                        .font(.system(size: 22 * scale))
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
                    .font(.system(size: 22 * scale))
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

    /// Skip buttons around the place in the list. Swiping does the same.
    private var guidedControls: some View {
        HStack {
            guidedSkip("chevron.left", label: "Previous", to: audio.currentIndex - 1)
            Spacer()
            Text("\(audio.currentIndex + 1) of \(audio.currentPlaylist.count)")
                .font(.system(size: 14 * scale, weight: .medium, design: .rounded))
                .monospacedDigit()
                .foregroundColor(.white.opacity(0.75))
            Spacer()
            guidedSkip("chevron.right", label: "Next", to: audio.currentIndex + 1)
        }
        .padding(.top, 8)
    }

    private func guidedSkip(_ icon: String, label: String, to index: Int) -> some View {
        let isAvailable = audio.currentPlaylist.indices.contains(index)
        return Button {
            withAnimation { audio.showGuided(at: index) }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 22 * scale, weight: .semibold))
                .foregroundColor(.white.opacity(isAvailable ? 1 : 0.25))
                .frame(width: 60, height: 60)
                .contentShape(Rectangle())
        }
        .disabled(!isAvailable)
        .accessibilityLabel(label)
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
    @Environment(\.typeScale) private var scale

    @Namespace private var indicator

    var body: some View {
        HStack(spacing: 2) {
            ForEach(options) { option in
                let isSelected = option == selection
                Button {
                    onSelect(option)
                } label: {
                    Text(option[keyPath: label])
                        .font(.system(size: 12 * scale, weight: .medium, design: .rounded))
                        .foregroundColor(isSelected ? .creamWhite : .creamWhite.opacity(0.5))
                        .padding(.horizontal, 12 * scale)
                        .padding(.vertical, 6 * scale)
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
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .background(Capsule().fill(.ultraThinMaterial))
        .environment(\.colorScheme, .dark)
        .overlay(Capsule().stroke(Color.creamWhite.opacity(0.1), lineWidth: 1))
        .animation(.snappy(duration: 0.25), value: selection)
    }
}

// MARK: – Scene picker

/// A plain "Scene" label. Tapping it opens the list of scenes above it;
/// choosing one closes it again.
private struct ScenePicker: View {
    let selection: Ambience
    let onSelect: (Ambience) -> Void
    @Environment(\.typeScale) private var scale

    @State private var isOpen = false

    var body: some View {
        VStack(spacing: 4) {
            if isOpen {
                sceneList
                    .transition(.opacity)
            }

            Button(action: toggle) {
                HStack(spacing: 5) {
                    Text("Scene")
                    Image(systemName: "chevron.up")
                        .font(.system(size: 10 * scale, weight: .semibold))
                        .rotationEffect(.degrees(isOpen ? 180 : 0))
                }
                .foregroundColor(.creamWhite.opacity(0.8))
                .padding(.horizontal, 20)
                .frame(height: 40)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Scene")
            .accessibilityValue(selection.displayName)
            .accessibilityHint(isOpen ? "Closes the list" : "Opens the list")
        }
        .font(.system(size: 13 * scale, weight: .medium, design: .rounded))
    }

    private var sceneList: some View {
        VStack(spacing: 2) {
            ForEach(Ambience.allCases) { ambience in
                let isSelected = ambience == selection
                Button {
                    onSelect(ambience)
                    toggle()
                } label: {
                    Text(ambience.displayName)
                        .foregroundColor(isSelected ? .creamWhite : .creamWhite.opacity(0.6))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color.creamWhite.opacity(isSelected ? 0.16 : 0))
                        )
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .padding(3)
        .frame(width: 160 * scale)
        .background(RoundedRectangle(cornerRadius: 17).fill(.ultraThinMaterial))
        .environment(\.colorScheme, .dark)
        .overlay(RoundedRectangle(cornerRadius: 17).stroke(Color.creamWhite.opacity(0.1), lineWidth: 1))
    }

    private func toggle() {
        withAnimation(.snappy(duration: 0.25)) { isOpen.toggle() }
    }
}
