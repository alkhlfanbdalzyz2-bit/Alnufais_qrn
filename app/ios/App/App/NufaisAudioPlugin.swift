import AVFoundation
import Capacitor
import MediaPlayer
import UIKit

/// مشغّل التلاوات: يكمل والشاشة مقفلة، وله أزرار على شاشة القفل، ويحمّل المقاطع للاستماع بدون إنترنت.
@objc(NufaisAudioPlugin)
final class NufaisAudioPlugin: CAPPlugin, CAPBridgedPlugin {
    let identifier = "NufaisAudioPlugin"
    let jsName = "NufaisAudio"
    let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "setQueue", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "toggle", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "next", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "previous", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "seek", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "setRate", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "stop", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "getState", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "download", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "removeDownload", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "downloads", returnType: CAPPluginReturnPromise)
    ]

    private struct Track: Codable {
        let id: String
        let url: String
        let title: String
        let tag: String
    }

    private let player = AVPlayer()
    private var queue: [Track] = []
    private var index = 0
    private var rate: Float = 1
    private var wantsPlay = false
    private var failed = false
    private var statusObservation: NSKeyValueObservation?
    private var itemObservation: NSKeyValueObservation?
    private var commandsReady = false
    private lazy var artwork: MPMediaItemArtwork? = {
        guard let path = Bundle.main.path(forResource: "sheikh", ofType: "jpg", inDirectory: "public"),
              let image = UIImage(contentsOfFile: path) else { return nil }
        return MPMediaItemArtwork(boundsSize: image.size) { _ in image }
    }()

    override func load() {
        player.addPeriodicTimeObserver(forInterval: CMTime(seconds: 0.5, preferredTimescale: 600), queue: .main) { [weak self] _ in
            self?.emit()
        }
        statusObservation = player.observe(\.timeControlStatus) { [weak self] _, _ in
            DispatchQueue.main.async { self?.emit(); self?.updateNowPlaying() }
        }
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(itemEnded(_:)), name: AVPlayerItem.didPlayToEndTimeNotification, object: nil)
        center.addObserver(self, selector: #selector(interrupted(_:)), name: AVAudioSession.interruptionNotification, object: nil)
    }

    // MARK: - التشغيل

    @objc func setQueue(_ call: CAPPluginCall) {
        let tracks = (call.getArray("items") ?? []).compactMap { Self.track(from: $0 as? [String: Any]) }
        let start = call.getInt("index") ?? 0
        guard tracks.indices.contains(start) else { return call.reject("empty queue") }
        DispatchQueue.main.async {
            self.queue = tracks
            self.setupCommands()
            self.open(start)
            call.resolve(self.state())
        }
    }

    @objc func toggle(_ call: CAPPluginCall) { onMain(call) { self.wantsPlay ? self.pause() : self.resume() } }
    @objc func next(_ call: CAPPluginCall) { onMain(call) { self.step(1) } }
    @objc func previous(_ call: CAPPluginCall) { onMain(call) { self.goBack() } }
    @objc func getState(_ call: CAPPluginCall) { onMain(call) {} }

    @objc func seek(_ call: CAPPluginCall) {
        let time = call.getDouble("time") ?? 0
        onMain(call) { self.seek(to: time) }
    }

    @objc func setRate(_ call: CAPPluginCall) {
        let value = min(max(call.getFloat("rate") ?? 1, 0.5), 2)
        onMain(call) {
            self.rate = value
            if self.wantsPlay { self.player.rate = value }
            self.updateNowPlaying()
        }
    }

    @objc func stop(_ call: CAPPluginCall) {
        onMain(call) {
            self.wantsPlay = false
            self.player.pause()
            self.player.replaceCurrentItem(with: nil)
            self.queue = []
            self.index = 0
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }

    private func onMain(_ call: CAPPluginCall, _ work: @escaping () -> Void) {
        DispatchQueue.main.async { work(); call.resolve(self.state()) }
    }

    private func open(_ newIndex: Int) {
        guard queue.indices.contains(newIndex) else { return }
        index = newIndex
        failed = false
        let track = queue[newIndex]
        let local = Self.fileURL(for: track)
        guard let source = FileManager.default.fileExists(atPath: local.path) ? local : URL(string: track.url) else { return }
        let item = AVPlayerItem(url: source)
        item.audioTimePitchAlgorithm = .timeDomain
        itemObservation = item.observe(\.status) { [weak self] item, _ in
            DispatchQueue.main.async {
                guard let self, item === self.player.currentItem else { return }
                if item.status == .failed { self.failed = true; self.wantsPlay = false }
                self.emit()
                self.updateNowPlaying()
            }
        }
        player.replaceCurrentItem(with: item)
        resume()
    }

    private func resume() {
        guard player.currentItem != nil else { return }
        if failed { return open(index) }
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio)
        try? session.setActive(true)
        if let item = player.currentItem, item.duration.isNumeric, item.currentTime() >= item.duration {
            player.seek(to: .zero)
        }
        wantsPlay = true
        player.playImmediately(atRate: rate)
        emit()
        updateNowPlaying()
    }

    private func pause() {
        wantsPlay = false
        player.pause()
        emit()
        updateNowPlaying()
    }

    private func step(_ delta: Int) {
        if queue.indices.contains(index + delta) { open(index + delta) }
    }

    private func goBack() {
        if player.currentTime().seconds > 4 || index == 0 { seek(to: 0) } else { step(-1) }
    }

    private func seek(to time: Double) {
        guard time.isFinite else { return }
        player.seek(to: CMTime(seconds: max(0, time), preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            DispatchQueue.main.async { self?.emit(); self?.updateNowPlaying() }
        }
    }

    @objc private func itemEnded(_ note: Notification) {
        DispatchQueue.main.async {
            guard let item = note.object as? AVPlayerItem, item === self.player.currentItem else { return }
            if self.queue.indices.contains(self.index + 1) { self.open(self.index + 1) } else { self.pause() }
        }
    }

    @objc private func interrupted(_ note: Notification) {
        guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        let options = AVAudioSession.InterruptionOptions(rawValue: note.userInfo?[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0)
        DispatchQueue.main.async {
            if type == .ended, options.contains(.shouldResume), self.wantsPlay { self.resume() }
            if type == .ended, !options.contains(.shouldResume), self.wantsPlay { self.pause() }
        }
    }

    // MARK: - الحالة وشاشة القفل

    private var duration: Double {
        guard let value = player.currentItem?.duration, value.isNumeric else { return 0 }
        return value.seconds
    }

    private var position: Double {
        let value = player.currentTime()
        return value.isNumeric ? value.seconds : 0
    }

    private func state() -> [String: Any] {
        [
            "id": queue.indices.contains(index) ? queue[index].id : "",
            "index": index,
            "count": queue.count,
            "playing": wantsPlay,
            "loading": wantsPlay && player.timeControlStatus != .playing,
            "failed": failed,
            "error": player.currentItem?.error.map { "\($0)" } ?? "",
            "position": position,
            "duration": duration,
            "rate": rate
        ]
    }

    private func emit() { notifyListeners("state", data: state()) }

    private func updateNowPlaying() {
        guard queue.indices.contains(index), player.currentItem != nil else { return }
        let track = queue[index]
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.title,
            MPMediaItemPropertyArtist: "الشيخ أحمد النفيس",
            MPMediaItemPropertyAlbumTitle: track.tag,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: position,
            MPNowPlayingInfoPropertyPlaybackRate: player.timeControlStatus == .playing ? rate : 0
        ]
        info[MPMediaItemPropertyArtwork] = artwork
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        let commands = MPRemoteCommandCenter.shared()
        commands.nextTrackCommand.isEnabled = queue.indices.contains(index + 1)
    }

    private func setupCommands() {
        if commandsReady { return }
        commandsReady = true
        let commands = MPRemoteCommandCenter.shared()
        func handle(_ command: MPRemoteCommand, _ work: @escaping (NufaisAudioPlugin) -> Void) {
            command.addTarget { [weak self] _ in
                guard let self else { return .commandFailed }
                DispatchQueue.main.async { work(self) }
                return .success
            }
        }
        handle(commands.playCommand) { $0.resume() }
        handle(commands.pauseCommand) { $0.pause() }
        handle(commands.togglePlayPauseCommand) { $0.wantsPlay ? $0.pause() : $0.resume() }
        handle(commands.nextTrackCommand) { $0.step(1) }
        handle(commands.previousTrackCommand) { $0.goBack() }
        commands.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let self, let event = event as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            DispatchQueue.main.async { self.seek(to: event.positionTime) }
            return .success
        }
    }

    // MARK: - التنزيلات

    private static let folder: URL = {
        var url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return url
    }()
    private static let ioQueue = DispatchQueue(label: "nufais.downloads")
    private static var indexURL: URL { folder.appendingPathComponent("index.json") }

    private static func readIndex() -> [Track] {
        guard let data = try? Data(contentsOf: indexURL) else { return [] }
        return (try? JSONDecoder().decode([Track].self, from: data)) ?? []
    }

    private static func writeIndex(_ tracks: [Track]) throws {
        try JSONEncoder().encode(tracks).write(to: indexURL, options: .atomic)
    }

    private static func fileURL(for track: Track) -> URL {
        let ext = URL(string: track.url)?.pathExtension.lowercased() ?? ""
        return folder.appendingPathComponent(track.id + "." + (["m4a", "mp3"].contains(ext) ? ext : "m4a"))
    }

    private static func track(from item: [String: Any]?) -> Track? {
        guard let item, let id = item["id"] as? String, let url = item["url"] as? String,
              id.range(of: "^[A-Za-z0-9_-]{1,40}$", options: .regularExpression) != nil,
              URL(string: url)?.scheme == "https" || isTestURL(url) else { return nil }
        return Track(id: id, url: url, title: item["title"] as? String ?? "تلاوة", tag: item["tag"] as? String ?? "")
    }

    private static func isTestURL(_ url: String) -> Bool {
        #if DEBUG
        return url.hasPrefix("http://localhost:8123/")
        #else
        return false
        #endif
    }

    @objc func download(_ call: CAPPluginCall) {
        guard let track = Self.track(from: call.options as? [String: Any]), let url = URL(string: track.url) else { return call.reject("bad track") }
        URLSession.shared.downloadTask(with: url) { temp, response, error in
            guard let temp, error == nil, (response as? HTTPURLResponse)?.statusCode == 200 else { return call.reject("download failed") }
            // ملف temp ينحذف أول ما ترجع هذي الدالة، فلازم ننقله هنا
            Self.ioQueue.sync {
                do {
                    let target = Self.fileURL(for: track)
                    try? FileManager.default.removeItem(at: target)
                    try FileManager.default.moveItem(at: temp, to: target)
                    try Self.writeIndex(Self.readIndex().filter { $0.id != track.id } + [track])
                    call.resolve()
                } catch { call.reject("save failed") }
            }
        }.resume()
    }

    @objc func removeDownload(_ call: CAPPluginCall) {
        let id = call.getString("id") ?? ""
        Self.ioQueue.async {
            let tracks = Self.readIndex()
            for track in tracks where track.id == id { try? FileManager.default.removeItem(at: Self.fileURL(for: track)) }
            try? Self.writeIndex(tracks.filter { $0.id != id })
            call.resolve()
        }
    }

    @objc func downloads(_ call: CAPPluginCall) {
        Self.ioQueue.async {
            let items = Self.readIndex().filter { FileManager.default.fileExists(atPath: Self.fileURL(for: $0).path) }
            call.resolve(["items": items.map { ["id": $0.id, "url": $0.url, "title": $0.title, "tag": $0.tag] }])
        }
    }
}
