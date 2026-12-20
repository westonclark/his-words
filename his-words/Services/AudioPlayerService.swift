import AVFoundation
import Combine
import MediaPlayer
import UIKit

/// Playback runs on a single long-lived `AVQueuePlayer`. The next track is
/// always enqueued behind the current one so AVFoundation buffers it while the
/// current one is still playing and advances without a gap — tearing down a
/// player per track (the old approach) meant a fresh network fetch and an
/// audible stop/start at every boundary.
final class AudioPlayerService: ObservableObject {
    @Published var isPlaying = false
    @Published var currentTrack: Track?
    @Published var currentPlaylist: [Track] = []
    @Published var currentIndex: Int = 0
    @Published private(set) var repeatMode: RepeatMode = PlaybackPreferences.repeatMode
    @Published var sessionSeconds: TimeInterval = 0
    /// The image to show for the current track.
    @Published private(set) var currentPlaylistImageName: String? = nil
    @Published var currentPlaylistTotalCount: Int = 0

    /// Position and length of the current track, for the scrubber.
    @Published var playbackTime: TimeInterval = 0
    @Published var playbackDuration: TimeInterval = 0

    /// Shows the affirmations as text to say aloud, with nothing playing. The
    /// queue stays empty throughout; `currentIndex` still tracks the place in
    /// the list. Kept between lists until turned off or the app is relaunched.
    @Published private(set) var isGuided = false

    /// What is playing and how — drives the voice / person toggles in the player.
    @Published private(set) var context: PlaybackContext?

    /// Supplies an on-disk file for a track when one has been downloaded.
    /// Injected at launch so the service can rebuild playlists on its own.
    var localURLProvider: ((Track) -> URL?)?

    /// Consulted before resuming or advancing playback. Track *selection* is
    /// already gated where it happens (e.g. `CollectionView` checks the
    /// trial before calling `start`/`play`), but once a track is loaded, the
    /// mini player, the player's own transport controls, and lock-screen
    /// commands can all resume or skip it without going through that gate —
    /// so this is checked again here, at the one place all of them funnel
    /// through, instead of relying on each call site to remember.
    var isPlaybackAllowed: (() -> Bool)?

    /// Called when a play/resume/skip attempt above is blocked, so the app can
    /// surface the paywall the same way a blocked track selection does.
    var onPlaybackBlocked: (() -> Void)?

    private let player = AVQueuePlayer()
    private var timeObserver: Any?
    private var currentItemObservation: NSKeyValueObservation?
    private var loopObserver: NSObjectProtocol?
    /// The playlist's image, for tracks without their own.
    private var playlistImageName: String?
    private var localURLOverrides: [UUID: URL] = [:]

    /// Which playlist index each queued item represents, so an advance to the
    /// next item can be reflected in the UI without re-deriving it from URLs.
    private var indexByItem: [ObjectIdentifier: Int] = [:]

    private var cachedArtwork: (imageName: String, artwork: MPMediaItemArtwork)?
    /// The image whose artwork is being built in the background, if any.
    private var pendingArtworkName: String?

    /// The playlist index the queue will be extended with next.
    private var nextIndexToEnqueue = 0

    /// How many tracks to keep queued behind the current one. Enough for a
    /// gapless advance; queueing the whole rest of a playlist made the player
    /// open every file at once, and that contention froze the main thread for
    /// seconds whenever playback started.
    private let tracksQueuedAhead = 1

    /// Set while the user drags the scrubber, so the time observer doesn't
    /// yank the thumb back to the playhead mid-gesture.
    private var isScrubbing = false

    /// Set while the queue is being rebuilt, so the resulting `currentItem`
    /// changes aren't mistaken for the player advancing on its own.
    private var isRebuilding = false

    init() {
        try? AVAudioSession.sharedInstance().setCategory(
            .playback,
            mode: .default,
            options: [.allowAirPlay, .allowBluetoothHFP]
        )
        activateAudioSession()

        player.actionAtItemEnd = .advance
        observeCurrentItem()
        observeTime()
        configureRemoteCommands()
    }

    deinit {
        if let timeObserver { player.removeTimeObserver(timeObserver) }
    }

    /// Activating the session can block while the system sets up audio, so it
    /// never runs on the main thread. Playback doesn't wait on it: AVPlayer
    /// activates the session itself if it starts first.
    private func activateAudioSession() {
        let session = AVAudioSession.sharedInstance()
        if #available(iOS 27.0, *) {
            session.activate(options: []) { _, _ in }
        } else {
            DispatchQueue.global(qos: .userInitiated).async {
                try? session.setActive(true)
            }
        }
    }

    // MARK: – Public API

    /// Starts a topic + ambience at the given track and plays straight through.
    func start(_ context: PlaybackContext, startingAt index: Int = 0) {
        self.context = context
        loadContextPlaylist(startingAt: index)
    }

    /// Plays the piano albums straight through. Clears the topic context so the
    /// voice and person toggles don't apply to them.
    func startPiano(at index: Int = 0) {
        context = nil
        play(playlist: Catalog.pianoTracks, startingAt: index)
    }

    /// Swaps the background sound, restarting the current track over it. The
    /// ambience versions of a track differ in length, so the position can't
    /// carry over.
    func setAmbience(_ ambience: Ambience) {
        guard var context, context.ambience != ambience else { return }
        context.ambience = ambience
        self.context = context
        PlaybackPreferences.ambience = ambience
        loadContextPlaylist(startingAt: currentIndex)
    }

    /// Swaps the narrator, restarting the current track in the new voice.
    func setVoice(_ voice: VoiceOption) {
        guard var context, context.voice != voice else { return }
        context.voice = voice
        self.context = context
        PlaybackPreferences.voice = voice
        loadContextPlaylist(startingAt: currentIndex)
    }

    /// Swaps 1st / 2nd person, restarting the current track in the new person.
    /// If the new playlist is shorter (e.g. female "you are" has 26 tracks),
    /// `loadContextPlaylist` clamps to its last track.
    func setPerson(_ person: PersonOption) {
        guard var context, context.person != person else { return }
        context.person = person
        self.context = context
        PlaybackPreferences.person = person
        loadContextPlaylist(startingAt: currentIndex)
    }

    func play(playlist: [Track], startingAt index: Int = 0, localURLs: [UUID: URL] = [:], imageName: String? = nil, totalCount: Int = 0) {
        localURLOverrides = localURLs
        currentPlaylist = playlist
        // Music and nature sounds have no words to show.
        if isGuided, !playlist.allSatisfy({ GuidedDeclaration.for($0) != nil }) { isGuided = false }
        playlistImageName = imageName
        currentPlaylistTotalCount = totalCount > 0 ? totalCount : playlist.count
        rebuildQueue(startingAt: index)
    }

    // Convenience for single-track play (used by mini-player tap etc.)
    func play(_ track: Track, localURL: URL? = nil) {
        var overrides: [UUID: URL] = [:]
        if let localURL { overrides[track.id] = localURL }
        play(playlist: [track], startingAt: 0, localURLs: overrides)
    }

    func togglePlayPause() {
        if isGuided { return setGuided(false) }
        guard player.currentItem != nil else {
            // Playback ran off the end of a non-looping playlist: the queue is
            // empty, so pressing play again starts over from the top.
            if !currentPlaylist.isEmpty, canResumePlayback() { rebuildQueue(startingAt: 0) }
            return
        }
        if isPlaying {
            player.pause()
            isPlaying = false
        } else {
            guard canResumePlayback() else { return }
            player.play()
            isPlaying = true
        }
        updateNowPlayingInfo()
    }

    func pause() {
        player.pause()
        isPlaying = false
        updateNowPlayingInfo()
    }

    /// Cycles off → whole playlist → current track, and remembers the choice.
    func cycleRepeatMode() {
        repeatMode = repeatMode.next
        PlaybackPreferences.repeatMode = repeatMode
        if let currentTrack { configureLooping(for: currentTrack) }
    }

    /// Loops the list about to be played, whatever was chosen before, so
    /// "Play All" never sticks on one track or stops at the end.
    func repeatWholeList() {
        repeatMode = .all
        PlaybackPreferences.repeatMode = .all
        if let currentTrack { configureLooping(for: currentTrack) }
    }

    private var repeatsPlaylist: Bool { repeatMode != .off }

    /// Skipping forward is the one jump the queue already holds buffered, so it
    /// advances rather than rebuilding.
    func next() {
        guard !currentPlaylist.isEmpty, canResumePlayback() else { return }
        if isGuided {
            rebuildQueue(startingAt: currentIndex + 1)
        } else if currentIndex + 1 < currentPlaylist.count {
            player.advanceToNextItem()
            // Sync now rather than waiting on the KVO hop, so a quick second
            // skip sees the new index and finds the following track queued.
            currentItemChanged()
        } else if repeatsPlaylist {
            rebuildQueue(startingAt: 0)
        } else {
            pause()
        }
    }

    func previous() {
        guard !currentPlaylist.isEmpty, canResumePlayback() else { return }
        if currentIndex - 1 >= 0 {
            rebuildQueue(startingAt: currentIndex - 1)
        } else if repeatsPlaylist {
            rebuildQueue(startingAt: currentPlaylist.count - 1)
        }
    }

    func stop() {
        clearQueue()
        currentPlaylist = []
        currentIndex = 0
        currentPlaylistTotalCount = 0
        playlistImageName = nil
        currentPlaylistImageName = nil
        currentTrack = nil
        context = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    /// Moves the thumb without seeking — called continuously during a drag.
    func beginScrub(to seconds: TimeInterval) {
        isScrubbing = true
        playbackTime = seconds
    }

    /// Commits the drag: seeks the player and resumes following the playhead.
    func endScrub(to seconds: TimeInterval) {
        playbackTime = seconds
        player.seek(
            to: CMTime(seconds: seconds, preferredTimescale: CMTimeScale(NSEC_PER_SEC)),
            toleranceBefore: .zero,
            toleranceAfter: .zero
        ) { [weak self] _ in
            self?.isScrubbing = false
            self?.updateNowPlayingInfo()
        }
    }

    func resetSessionTime() {
        sessionSeconds = 0
    }

    // MARK: – Guided

    /// Switches between listening and reading, staying on the same affirmation.
    /// Going back to listening starts it from the beginning.
    func setGuided(_ guided: Bool) {
        guard guided != isGuided, guided || canResumePlayback() else { return }
        isGuided = guided
        rebuildQueue(startingAt: currentIndex)
    }

    func showGuided(at index: Int) {
        guard isGuided, index != currentIndex else { return }
        rebuildQueue(startingAt: index)
    }

    private func canResumePlayback() -> Bool {
        guard isPlaybackAllowed?() ?? true else {
            onPlaybackBlocked?()
            return false
        }
        return true
    }

    // MARK: – Queue

    private func loadContextPlaylist(startingAt index: Int) {
        guard let context else { return }
        let tracks = Catalog.tracks(for: context)
        guard !tracks.isEmpty else { return }

        let overrides = Dictionary(
            uniqueKeysWithValues: tracks.compactMap { track -> (UUID, URL)? in
                guard let url = localURLProvider?(track) else { return nil }
                return (track.id, url)
            }
        )
        play(
            playlist: tracks,
            startingAt: min(max(index, 0), tracks.count - 1),
            localURLs: overrides,
            imageName: context.imageName
        )
    }

    /// Restarts the queue at `index`. Only jumps need this; ordinary
    /// track-to-track advances are handled by the queue, topped up as it goes.
    private func rebuildQueue(startingAt index: Int) {
        guard !currentPlaylist.isEmpty else { return }
        let start = min(max(index, 0), currentPlaylist.count - 1)

        isRebuilding = true
        clearQueue()
        if isGuided {
            isRebuilding = false
            currentIndex = start
            setCurrentTrack(currentPlaylist[start])
            updateNowPlayingInfo()
            return
        }
        nextIndexToEnqueue = start
        enqueueTracks(through: start + tracksQueuedAhead)
        isRebuilding = false

        configureLooping(for: currentPlaylist[start])

        currentIndex = start
        setCurrentTrack(currentPlaylist[start])
        playbackTime = 0
        playbackDuration = 0

        player.play()
        isPlaying = true
        updateNowPlayingInfo()
    }

    /// Appends playlist tracks to the queue up to and including `last`.
    private func enqueueTracks(through last: Int) {
        let end = min(last, currentPlaylist.count - 1)
        while nextIndexToEnqueue <= end {
            let offset = nextIndexToEnqueue
            nextIndexToEnqueue += 1
            let track = currentPlaylist[offset]
            guard let url = localURLOverrides[track.id] ?? URL(string: track.streamURL) else { continue }
            let item = AVPlayerItem(url: url)
            indexByItem[ObjectIdentifier(item)] = offset
            player.insert(item, after: nil)
        }
    }

    /// Shows the track with its own cover, or the playlist's if it has none.
    private func setCurrentTrack(_ track: Track) {
        currentTrack = track
        let imageName = isGuided ? GuidedDeclaration.imageName : track.imageName ?? playlistImageName
        if currentPlaylistImageName != imageName { currentPlaylistImageName = imageName }
    }

    private func clearQueue() {
        if let loopObserver {
            NotificationCenter.default.removeObserver(loopObserver)
            self.loopObserver = nil
        }
        player.actionAtItemEnd = .advance
        player.pause()
        player.removeAllItems()
        indexByItem.removeAll()
        isPlaying = false
        isScrubbing = false
        playbackTime = 0
        playbackDuration = 0
    }

    /// A track that should replay — an endless loop, or any track under repeat
    /// one — rewinds in place at the end rather than letting the queue advance,
    /// which would re-fetch the file and put a gap in the loop. Skipping still
    /// moves on, since `advanceToNextItem` ignores `actionAtItemEnd`.
    private func configureLooping(for track: Track) {
        if let loopObserver {
            NotificationCenter.default.removeObserver(loopObserver)
            self.loopObserver = nil
        }
        player.actionAtItemEnd = .advance
        let isEndlessLoop = track.isLoop && currentPlaylist.count == 1
        guard isEndlessLoop || repeatMode == .one else { return }
        player.actionAtItemEnd = .none
        loopObserver = NotificationCenter.default.addObserver(
            forName: .AVPlayerItemDidPlayToEndTime,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            guard let self else { return }
            self.player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
            self.player.play()
        }
    }

    // MARK: – Observation

    /// The queue advancing on its own is the only place `currentIndex` moves
    /// without an explicit rebuild, so the UI follows the player rather than
    /// the other way round.
    private func observeCurrentItem() {
        currentItemObservation = player.observe(\.currentItem, options: [.new]) { [weak self] _, _ in
            guard let self, !self.isRebuilding else { return }
            DispatchQueue.main.async { self.currentItemChanged() }
        }
    }

    private func currentItemChanged() {
        guard !isGuided else { return }
        guard let item = player.currentItem else {
            // Queue drained: loop back to the top, or hold at the end of the
            // last track rather than clearing it (which would blank the player).
            if repeatsPlaylist, !currentPlaylist.isEmpty {
                rebuildQueue(startingAt: 0)
            } else {
                pause()
            }
            return
        }
        guard let index = indexByItem[ObjectIdentifier(item)] else { return }
        enqueueTracks(through: index + tracksQueuedAhead)
        currentIndex = index
        setCurrentTrack(currentPlaylist[index])
        playbackTime = 0
        playbackDuration = 0
        updateNowPlayingInfo()
    }

    private func observeTime() {
        // Ticks only while playing. `sessionSeconds` advances by the tick length,
        // so the trial timer measures real listening time at any interval.
        let tick = 0.25
        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: tick, preferredTimescale: CMTimeScale(NSEC_PER_SEC)),
            queue: .main
        ) { [weak self] time in
            guard let self else { return }
            self.sessionSeconds += tick
            guard !self.isScrubbing else { return }
            self.playbackTime = time.seconds
            let length = self.player.currentItem?.duration.seconds ?? .nan
            if length.isFinite, length > 0, self.playbackDuration != length {
                self.playbackDuration = length
                self.updateNowPlayingInfo()
            }
        }
    }

    // MARK: – Control Center / Lock Screen

    private func configureRemoteCommands() {
        let commandCenter = MPRemoteCommandCenter.shared()

        commandCenter.playCommand.addTarget { [weak self] _ in
            guard let self, self.player.currentItem != nil else { return .noSuchContent }
            if !self.isPlaying { self.togglePlayPause() }
            return .success
        }
        commandCenter.pauseCommand.addTarget { [weak self] _ in
            guard let self, self.isPlaying else { return .commandFailed }
            self.pause()
            return .success
        }
        commandCenter.togglePlayPauseCommand.addTarget { [weak self] _ in
            self?.togglePlayPause()
            return .success
        }
        commandCenter.nextTrackCommand.addTarget { [weak self] _ in
            self?.next()
            return .success
        }
        commandCenter.previousTrackCommand.addTarget { [weak self] _ in
            self?.previous()
            return .success
        }
    }

    private func updateNowPlayingInfo() {
        guard currentTrack != nil, !isGuided else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }

        var info: [String: Any] = [
            MPMediaItemPropertyTitle: currentTrack?.title ?? "His Words",
            MPMediaItemPropertyPlaybackDuration: playbackDuration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: playbackTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
        ]
        if let verse = currentTrack?.verse {
            info[MPMediaItemPropertyArtist] = verse
        }
        if let artwork = artwork(for: currentPlaylistImageName) {
            info[MPMediaItemPropertyArtwork] = artwork
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// The lock-screen artwork for a playlist image, built once per image.
    /// Now Playing info is refreshed on every play, pause, skip and seek, so it
    /// is cached; and decoding and cropping the full-size photo takes long
    /// enough to stall the UI, so a new one is built off the main thread and
    /// the Now Playing info refreshed once it's ready.
    private func artwork(for imageName: String?) -> MPMediaItemArtwork? {
        guard let imageName else { return nil }
        if let cachedArtwork, cachedArtwork.imageName == imageName {
            return cachedArtwork.artwork
        }
        guard pendingArtworkName != imageName else { return nil }
        pendingArtworkName = imageName
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let squareImage = UIImage(named: imageName)?.croppedToSquare() else { return }
            DispatchQueue.main.async {
                guard let self, self.pendingArtworkName == imageName else { return }
                self.pendingArtworkName = nil
                let artwork = MPMediaItemArtwork(boundsSize: squareImage.size) { _ in squareImage }
                self.cachedArtwork = (imageName, artwork)
                self.updateNowPlayingInfo()
            }
        }
        return nil
    }
}

private extension UIImage {
    /// Lock screen and Control Center render `MPMediaItemArtwork` in a square
    /// frame, so a non-square source (e.g. a 4:3 ambience photo) gets
    /// letterboxed there even though it looks fine as a full-bleed player
    /// background. Center-crop to a square before handing it to the artwork API.
    ///
    /// The result is also downscaled to `maxSide` pixels. The system artwork
    /// consumer runs out of process with a tight memory budget, and older
    /// devices/OS versions silently drop multi-thousand-pixel bitmaps.
    func croppedToSquare(maxSide: CGFloat = 600) -> UIImage {
        // Pixel dimensions, independent of the asset's `scale`.
        let pixelSize = CGSize(width: size.width * scale, height: size.height * scale)
        let sourceSide = min(pixelSize.width, pixelSize.height)
        let outputSide = min(sourceSide, maxSide)
        let ratio = outputSide / sourceSide

        // Some source photos carry an EXIF orientation tag, so the raw
        // `cgImage` pixel buffer doesn't match `size`/`imageOrientation`
        // (e.g. a landscape buffer that's meant to display as portrait).
        // Drawing through `draw(in:)` applies that orientation for us,
        // instead of cropping the unrotated buffer directly.
        let drawSize = CGSize(width: pixelSize.width * ratio, height: pixelSize.height * ratio)
        let origin = CGPoint(x: (outputSide - drawSize.width) / 2, y: (outputSide - drawSize.height) / 2)
        let format = UIGraphicsImageRendererFormat.preferred()
        format.scale = 1
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: CGSize(width: outputSide, height: outputSide), format: format)
        return renderer.image { _ in
            draw(in: CGRect(origin: origin, size: drawSize))
        }
    }
}
