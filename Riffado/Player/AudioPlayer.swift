import AVFoundation
import MediaPlayer
import Observation

@Observable @MainActor
final class AudioPlayer {
    struct Track: Equatable {
        let id: String
        let title: String
        let subtitle: String?
        let duration: TimeInterval
    }

    static let rates: [Float] = [0.75, 1, 1.25, 1.5, 2]
    private static let skipInterval: TimeInterval = 15

    private(set) var current: Track?
    private(set) var isPlaying = false
    private(set) var isLoading = false
    /// Playback is wanted but waiting on the network.
    private(set) var isBuffering = false
    private(set) var currentTime: TimeInterval = 0
    private(set) var duration: TimeInterval = 0
    private(set) var errorMessage: String?
    private(set) var rate: Float = 1

    @ObservationIgnored private var player: AVPlayer?
    @ObservationIgnored private var api: (any RecordingsAPI)?
    @ObservationIgnored private var timeObserver: Any?
    @ObservationIgnored private var statusObservation: NSKeyValueObservation?
    @ObservationIgnored private var itemObservation: NSKeyValueObservation?
    @ObservationIgnored private var endObserver: NSObjectProtocol?
    @ObservationIgnored private var interruptionObserver: NSObjectProtocol?
    @ObservationIgnored private var loadTask: Task<Void, Never>?
    @ObservationIgnored private var lastRecovery = Date.distantPast
    @ObservationIgnored private var remoteCommandsConfigured = false

    /// Playing, or about to once the buffer fills.
    private var wantsPlayback: Bool { isPlaying || isBuffering }

    /// Starts the track, or toggles play and pause when it is already loaded.
    func toggle(track: Track, api: any RecordingsAPI) {
        if current?.id == track.id, player != nil {
            wantsPlayback ? pause() : resume()
            return
        }
        load(track: track, api: api, startAt: 0, autoplay: true)
    }

    /// Skips inside the loaded track, or starts the track at the skipped position when it is not loaded.
    func skip(track: Track, api: any RecordingsAPI, by seconds: TimeInterval) {
        if current?.id == track.id, player != nil { skip(by: seconds); return }
        if current?.id == track.id, isLoading { return }
        load(track: track, api: api, startAt: max(0, seconds), autoplay: true)
    }

    func resume() {
        guard let player else { return }
        if duration > 0, currentTime >= duration - 0.5 { seek(to: 0) }
        activateSession()
        player.play()
        player.rate = rate
    }

    func pause() {
        player?.pause()
    }

    func skip(by seconds: TimeInterval) {
        seek(to: min(max(0, currentTime + seconds), max(duration, 0)))
    }

    func seek(to time: TimeInterval) {
        guard let player else { return }
        let target = max(0, time)
        currentTime = target
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
        updateNowPlaying()
    }

    func setRate(_ newRate: Float) {
        rate = newRate
        player?.defaultRate = newRate
        if wantsPlayback { player?.rate = newRate }
        updateNowPlaying()
    }

    func stop() {
        loadTask?.cancel()
        teardown()
        current = nil
        isPlaying = false
        isBuffering = false
        isLoading = false
        currentTime = 0
        duration = 0
        errorMessage = nil
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func load(track: Track, api: any RecordingsAPI, startAt: TimeInterval, autoplay: Bool, recovering: Bool = false) {
        loadTask?.cancel()
        teardown()
        self.api = api
        current = track
        duration = track.duration
        currentTime = startAt
        errorMessage = nil
        isPlaying = false
        isBuffering = false
        isLoading = true
        if recovering { lastRecovery = .now }

        loadTask = Task { [weak self] in
            do {
                let source = try await api.audioSource(id: track.id)
                guard !Task.isCancelled else { return }
                self?.attach(source: source, startAt: startAt, autoplay: autoplay)
            } catch is CancellationError {
            } catch {
                guard !Task.isCancelled else { return }
                self?.fail(error.userMessage)
            }
        }
    }

    private func attach(source: AudioSource, startAt: TimeInterval, autoplay: Bool) {
        configureRemoteCommands()
        activateSession()

        // The header key is not in the SDK headers but AVFoundation honours it.
        let options: [String: Any]? = source.headers.isEmpty ? nil : ["AVURLAssetHTTPHeaderFieldsKey": source.headers]
        let item = AVPlayerItem(asset: AVURLAsset(url: source.url, options: options))
        let player = AVPlayer(playerItem: item)
        player.defaultRate = rate
        player.automaticallyWaitsToMinimizeStalling = true
        self.player = player

        timeObserver = player.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main
        ) { [weak self] time in
            MainActor.assumeIsolated { self?.tick(time) }
        }
        statusObservation = player.observe(\.timeControlStatus, options: [.new]) { [weak self] player, _ in
            let status = player.timeControlStatus
            Task { @MainActor in self?.timeControlChanged(status) }
        }
        itemObservation = item.observe(\.status, options: [.new]) { [weak self] item, _ in
            let status = item.status
            Task { @MainActor in self?.itemStatusChanged(status) }
        }
        endObserver = NotificationCenter.default.addObserver(
            forName: AVPlayerItem.didPlayToEndTimeNotification, object: item, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.didFinish() }
        }
        interruptionObserver = NotificationCenter.default.addObserver(
            forName: AVAudioSession.interruptionNotification, object: nil, queue: .main
        ) { [weak self] note in
            let type = (note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt).flatMap(AVAudioSession.InterruptionType.init)
            let options = (note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt).map(AVAudioSession.InterruptionOptions.init)
            MainActor.assumeIsolated {
                if type == .ended, options?.contains(.shouldResume) == true { self?.resume() }
            }
        }

        if startAt > 0 { player.seek(to: CMTime(seconds: startAt, preferredTimescale: 600)) }
        isLoading = false
        if autoplay {
            player.play()
            player.rate = rate
        }
        updateNowPlaying()
    }

    private func tick(_ time: CMTime) {
        guard time.isNumeric else { return }
        currentTime = time.seconds
        if let item = player?.currentItem, item.duration.isNumeric, item.duration.seconds > 0 {
            duration = item.duration.seconds
        }
    }

    private func timeControlChanged(_ status: AVPlayer.TimeControlStatus) {
        isPlaying = status == .playing
        isBuffering = status == .waitingToPlayAtSpecifiedRate
        updateNowPlaying()
    }

    private func itemStatusChanged(_ status: AVPlayerItem.Status) {
        guard status == .failed else { return }
        recoverOnce()
    }

    /// Signed storage links expire after a few minutes, so a failed item is rebuilt from a fresh link (at most every 20 s).
    private func recoverOnce() {
        guard let track = current, let api, Date.now.timeIntervalSince(lastRecovery) > 20 else {
            fail("Playback failed. Check your connection and try again.")
            return
        }
        load(track: track, api: api, startAt: currentTime, autoplay: wantsPlayback, recovering: true)
    }

    private func didFinish() {
        player?.pause()
        seek(to: 0)
        isPlaying = false
        isBuffering = false
        updateNowPlaying()
    }

    private func fail(_ message: String) {
        teardown()
        isLoading = false
        isPlaying = false
        isBuffering = false
        errorMessage = message
    }

    private func teardown() {
        if let timeObserver { player?.removeTimeObserver(timeObserver) }
        timeObserver = nil
        statusObservation = nil
        itemObservation = nil
        if let endObserver { NotificationCenter.default.removeObserver(endObserver) }
        if let interruptionObserver { NotificationCenter.default.removeObserver(interruptionObserver) }
        endObserver = nil
        interruptionObserver = nil
        player?.pause()
        player = nil
    }

    private func activateSession() {
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
    }

    private func updateNowPlaying() {
        guard let current else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: current.title,
            MPMediaItemPropertyPlaybackDuration: max(duration, current.duration),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: currentTime,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? Double(rate) : 0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: Double(rate),
        ]
        if let subtitle = current.subtitle { info[MPMediaItemPropertyArtist] = subtitle }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    private func configureRemoteCommands() {
        guard !remoteCommandsConfigured else { return }
        remoteCommandsConfigured = true
        let center = MPRemoteCommandCenter.shared()
        let interval = NSNumber(value: Self.skipInterval)

        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.togglePlayPauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                self.wantsPlayback ? self.pause() : self.resume()
            }
            return .success
        }
        center.skipForwardCommand.preferredIntervals = [interval]
        center.skipForwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skip(by: Self.skipInterval) }
            return .success
        }
        center.skipBackwardCommand.preferredIntervals = [interval]
        center.skipBackwardCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skip(by: -Self.skipInterval) }
            return .success
        }
        center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            let position = event.positionTime
            Task { @MainActor in self?.seek(to: position) }
            return .success
        }
    }
}
