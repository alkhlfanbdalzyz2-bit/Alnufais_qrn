import AVFoundation
import MediaPlayer
import UIKit

/// موضع التلاوة منفصل عن المشغّل حتى لا يُعاد رسم الشاشات كلها مرتين في الثانية.
final class PlayerClock: ObservableObject {
    @Published var position: Double = 0
    @Published var duration: Double = 0
}

enum SleepTimer: Hashable { case off, minutes(Int), endOfTrack }

/// يكمل والشاشة مقفلة، وله أزرار على شاشة القفل، ويتذكر أين توقفت.
final class Player: ObservableObject {
    static let shared = Player()
    static let rates: [Float] = [0.75, 1, 1.25, 1.5]

    @Published private(set) var queue: [Track] = []
    @Published private(set) var index = 0
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var rate: Float = 1
    @Published private(set) var sleep = SleepTimer.off
    @Published var error: String?
    let clock = PlayerClock()

    private(set) var lastError: Error?
    /// تقرؤه شاشة المشغّل لعرض المقاطع المرئية.
    let player = AVPlayer()
    private var observers: [NSKeyValueObservation] = []
    private var itemObserver: NSKeyValueObservation?
    private var pendingSeek: Double?
    private var failed = false
    private var loaded = false
    private var sleepWork: DispatchWorkItem?
    private var lastSave = Date.distantPast
    private lazy var artwork: MPMediaItemArtwork? = UIImage(named: "Sheikh").map(Self.makeArtwork)

    private struct Saved: Codable { let queue: [Track]; let index: Int; let position: Double; let duration: Double }

    var current: Track? { queue.indices.contains(index) ? queue[index] : nil }
    var hasNext: Bool { queue.indices.contains(index + 1) }

    private init() {
        player.audiovisualBackgroundPlaybackPolicy = .continuesIfPossible // صوت المقطع المرئي يكمل والشاشة مقفلة
        player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] _ in self?.tick() }
        observers.append(player.observe(\.timeControlStatus) { [weak self] _, _ in
            DispatchQueue.main.async { self?.refresh() }
        })
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(itemEnded(_:)), name: AVPlayerItem.didPlayToEndTimeNotification, object: nil)
        center.addObserver(self, selector: #selector(interrupted(_:)), name: AVAudioSession.interruptionNotification, object: nil)
        center.addObserver(self, selector: #selector(routeChanged(_:)), name: AVAudioSession.routeChangeNotification, object: nil)
        center.addObserver(self, selector: #selector(goingAway), name: UIApplication.willResignActiveNotification, object: nil)
        center.addObserver(self, selector: #selector(goingAway), name: UIApplication.willTerminateNotification, object: nil)
        setupCommands()
        restore()
    }

    // MARK: - التشغيل

    func play(_ tracks: [Track], at id: String) {
        guard let start = tracks.firstIndex(where: { $0.id == id }) else { return }
        if current?.id == id, queue == tracks { return isPlaying ? () : resume() }
        queue = tracks
        open(start)
    }

    func toggle() { isPlaying ? pause() : resume() }

    func resume() {
        guard current != nil else { return }
        if failed || !loaded { return open(index, from: failed ? clock.position : pendingSeek ?? 0) }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
        if clock.duration > 0, clock.position >= clock.duration - 0.5 { player.seek(to: .zero) }
        isPlaying = true
        player.playImmediately(atRate: rate)
        refresh()
    }

    func pause() {
        isPlaying = false
        player.pause()
        persist()
        refresh()
    }

    func stop() {
        pause()
        player.replaceCurrentItem(with: nil)
        loaded = false
        queue = []
        index = 0
        setSleep(.off)
        UserDefaults.standard.removeObject(forKey: "lastPlayed")
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func next() { if hasNext { open(index + 1) } }
    func jump(to position: Int) { if queue.indices.contains(position) { open(position) } }

    func previous() {
        if clock.position > 4 || index == 0 { seek(to: 0) } else { open(index - 1) }
    }

    func skip(_ seconds: Double) { seek(to: min(max(0, clock.position + seconds), max(0, clock.duration - 1))) }

    func seek(to seconds: Double) {
        guard seconds.isFinite else { return }
        clock.position = seconds
        if !loaded { pendingSeek = seconds; return }
        player.seek(to: CMTime(seconds: seconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            DispatchQueue.main.async { self?.refresh() }
        }
    }

    func setRate(_ value: Float) {
        rate = value
        if isPlaying { player.rate = value }
        refresh()
    }

    func setSleep(_ value: SleepTimer) {
        sleepWork?.cancel()
        sleepWork = nil
        sleep = value
        guard case .minutes(let minutes) = value else { return }
        let work = DispatchWorkItem { [weak self] in self?.pause(); self?.sleep = .off }
        sleepWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + Double(minutes) * 60, execute: work)
    }

    private func open(_ newIndex: Int, from start: Double = 0) {
        index = newIndex
        failed = false
        lastError = nil
        clock.position = start
        clock.duration = 0
        pendingSeek = start > 1 ? start : nil
        guard let track = current else { return }
        let local = Downloads.file(for: track)
        guard let source = FileManager.default.fileExists(atPath: local.path) ? local : URL(string: track.url) else { return }
        var options: [String: Any] = [:]
        // بعض الخوادم لا تذكر أن الملف صوتي
        if #available(iOS 17.0, *), !source.isFileURL {
            options[AVURLAssetOverrideMIMETypeKey] = ["mp3": "audio/mpeg", "mp4": "video/mp4"][source.pathExtension.lowercased()] ?? "audio/mp4"
        }
        let item = AVPlayerItem(asset: AVURLAsset(url: source, options: options))
        item.audioTimePitchAlgorithm = .timeDomain
        itemObserver = item.observe(\.status) { [weak self] item, _ in
            DispatchQueue.main.async { self?.statusChanged(item) }
        }
        player.replaceCurrentItem(with: item)
        loaded = true
        resume()
        persist()
    }

    private func statusChanged(_ item: AVPlayerItem) {
        guard item === player.currentItem else { return }
        if item.status == .readyToPlay, let start = pendingSeek {
            pendingSeek = nil
            seek(to: start)
        }
        if item.status == .failed {
            failed = true
            lastError = item.error
            isPlaying = false
            error = L("تعذّر تشغيل المقطع. تأكد من الاتصال بالإنترنت، أو استمع إلى ما نزّلته.", "This recitation could not be played. Check your connection, or play one of your downloads.")
        }
        refresh()
    }

    @objc private func itemEnded(_ note: Notification) {
        DispatchQueue.main.async {
            guard let item = note.object as? AVPlayerItem, item === self.player.currentItem else { return }
            if let id = self.current?.id { Task { @MainActor in Library.shared.markListened(id) } }
            if self.sleep == .endOfTrack { self.sleep = .off; return self.pause() }
            if self.hasNext { self.next() } else { self.pause() }
        }
    }

    @objc private func interrupted(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              AVAudioSession.InterruptionType(rawValue: raw) == .ended else { return }
        let options = AVAudioSession.InterruptionOptions(rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
        DispatchQueue.main.async {
            guard self.isPlaying else { return }
            options.contains(.shouldResume) ? self.resume() : self.pause()
        }
    }

    /// نزع السماعة يوقف التلاوة.
    @objc private func routeChanged(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
              AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable else { return }
        DispatchQueue.main.async { if self.isPlaying { self.pause() } }
    }

    @objc private func goingAway() { persist() }

    // MARK: - الحالة

    private func tick() {
        guard loaded, pendingSeek == nil else { return }
        let time = player.currentTime()
        if time.isNumeric { clock.position = time.seconds }
        if let value = player.currentItem?.duration, value.isNumeric, value.seconds != clock.duration {
            clock.duration = value.seconds
            updateNowPlaying()
        }
        if isPlaying, Date().timeIntervalSince(lastSave) > 10 { persist() }
    }

    private func refresh() {
        tick()
        let loading = isPlaying && player.timeControlStatus != .playing
        if loading != isLoading { isLoading = loading }
        updateNowPlaying()
    }

    private func persist() {
        lastSave = Date()
        guard current != nil, let data = try? JSONEncoder().encode(Saved(queue: queue, index: index, position: clock.position, duration: clock.duration)) else { return }
        UserDefaults.standard.set(data, forKey: "lastPlayed")
    }

    private func restore() {
        guard let data = UserDefaults.standard.data(forKey: "lastPlayed"), let saved = try? JSONDecoder().decode(Saved.self, from: data),
              saved.queue.indices.contains(saved.index) else { return }
        queue = saved.queue
        index = saved.index
        clock.position = saved.position
        clock.duration = saved.duration
        pendingSeek = saved.position
    }

    // MARK: - شاشة القفل

    /// يستدعي النظام هذه الدالة من خيط آخر، فلا يجوز ربطها بالخيط الرئيسي.
    private static func makeArtwork(_ image: UIImage) -> MPMediaItemArtwork {
        let side = CGSize(width: 600, height: 600)
        let square = UIGraphicsImageRenderer(size: side).image { context in
            UIColor(red: 0.07, green: 0.23, blue: 0.17, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: side))
            image.draw(in: CGRect(origin: .zero, size: side))
        }
        return MPMediaItemArtwork(boundsSize: side) { _ in square }
    }

    private func updateNowPlaying() {
        guard let track = current, loaded else { return }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title.tr,
            MPMediaItemPropertyArtist: L("الشيخ أحمد النفيس", "Sheikh Ahmad Alnufais"),
            MPMediaItemPropertyAlbumTitle: track.tag.tr,
            MPMediaItemPropertyPlaybackDuration: clock.duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: clock.position,
            MPNowPlayingInfoPropertyPlaybackRate: player.timeControlStatus == .playing ? rate : 0
        ]
        info[MPMediaItemPropertyArtwork] = artwork
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPRemoteCommandCenter.shared().nextTrackCommand.isEnabled = hasNext
    }

    private func setupCommands() {
        let commands = MPRemoteCommandCenter.shared()
        func handle(_ command: MPRemoteCommand, _ work: @escaping (Player) -> Void) {
            command.addTarget { [weak self] _ in
                guard let self else { return .commandFailed }
                DispatchQueue.main.async { work(self) }
                return .success
            }
        }
        handle(commands.playCommand) { $0.resume() }
        handle(commands.pauseCommand) { $0.pause() }
        handle(commands.togglePlayPauseCommand) { $0.toggle() }
        handle(commands.nextTrackCommand) { $0.next() }
        handle(commands.previousTrackCommand) { $0.previous() }
        commands.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self, let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            DispatchQueue.main.async { self.seek(to: event.positionTime) }
            return .success
        }
    }
}
