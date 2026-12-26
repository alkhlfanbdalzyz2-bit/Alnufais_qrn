import Foundation

/// تنزيل التلاوات للاستماع دون إنترنت. يكمل التنزيل حتى لو خرج المستخدم من التطبيق.
final class Downloads: NSObject, ObservableObject, URLSessionDownloadDelegate {
    static let shared = Downloads()
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var progress: [String: Double] = [:]
    @Published var error: String?
    var backgroundDone: (() -> Void)?

    private lazy var session: URLSession = {
        let config = URLSessionConfiguration.background(withIdentifier: "com.alnufaisqrn.app.downloads")
        config.sessionSendsLaunchEvents = true
        config.isDiscretionary = false
        return URLSession(configuration: config, delegate: self, delegateQueue: .main)
    }()

    private static let folder: URL = {
        var url = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("audio", isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
        return url
    }()
    private static let index = folder.appendingPathComponent("index.json")

    private override init() {
        super.init()
        let saved = (try? Data(contentsOf: Self.index)).flatMap { try? JSONDecoder().decode([Track].self, from: $0) } ?? []
        tracks = saved.filter { FileManager.default.fileExists(atPath: Self.file(for: $0).path) }
        session.getAllTasks { tasks in
            DispatchQueue.main.async { tasks.compactMap(Self.track).forEach { self.progress[$0.id] = self.progress[$0.id] ?? 0 } }
        }
    }

    static func file(for track: Track) -> URL {
        let ext = URL(string: track.url)?.pathExtension.lowercased() ?? ""
        return folder.appendingPathComponent(track.id + "." + (["m4a", "mp3", "mp4"].contains(ext) ? ext : "m4a"))
    }

    private static func track(_ task: URLSessionTask) -> Track? {
        task.taskDescription.flatMap { try? JSONDecoder().decode(Track.self, from: Data($0.utf8)) }
    }

    func isSaved(_ id: String) -> Bool { tracks.contains { $0.id == id } }

    var size: String {
        let bytes = tracks.reduce(Int64(0)) { total, track in
            total + Int64((try? Self.file(for: track).resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0)
        }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }

    func start(_ track: Track) {
        guard !isSaved(track.id), progress[track.id] == nil, let url = URL(string: track.url), url.scheme == "https",
              let json = try? JSONEncoder().encode(track) else { return }
        progress[track.id] = 0
        let task = session.downloadTask(with: url)
        task.taskDescription = String(decoding: json, as: UTF8.self)
        task.resume()
    }

    func cancel(_ id: String) {
        progress[id] = nil
        session.getAllTasks { tasks in tasks.filter { Self.track($0)?.id == id }.forEach { $0.cancel() } }
    }

    func remove(_ id: String) {
        tracks.filter { $0.id == id }.forEach { try? FileManager.default.removeItem(at: Self.file(for: $0)) }
        tracks.removeAll { $0.id == id }
        save()
    }

    private func save() { try? JSONEncoder().encode(tracks).write(to: Self.index, options: .atomic) }

    // MARK: - URLSession (كلها على الخيط الرئيسي)

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didWriteData _: Int64, totalBytesWritten done: Int64, totalBytesExpectedToWrite total: Int64) {
        guard let id = Self.track(downloadTask)?.id, total > 0 else { return }
        let value = Double(done) / Double(total)
        if value - (progress[id] ?? 0) > 0.01 { progress[id] = value }
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        guard let track = Self.track(downloadTask) else { return }
        // الملف المؤقت يُحذف فور انتهاء هذه الدالة
        do {
            guard (downloadTask.response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let target = Self.file(for: track)
            try? FileManager.default.removeItem(at: target)
            try FileManager.default.moveItem(at: location, to: target)
            tracks.removeAll { $0.id == track.id }
            tracks.insert(track, at: 0)
            save()
        } catch {
            self.error = L("لم يكتمل تنزيل «\(track.title)». حاول مرة أخرى.", "“\(track.title.tr)” did not finish downloading. Please try again.")
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let track = Self.track(task) else { return }
        progress[track.id] = nil
        if let error, (error as? URLError)?.code != .cancelled {
            self.error = L("لم يكتمل تنزيل «\(track.title)». تأكد من الاتصال وحاول مرة أخرى.", "“\(track.title.tr)” did not finish downloading. Check your connection and try again.")
        }
    }

    func urlSessionDidFinishEvents(forBackgroundURLSession session: URLSession) {
        backgroundDone?()
        backgroundDone = nil
    }
}
