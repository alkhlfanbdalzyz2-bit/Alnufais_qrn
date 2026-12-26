import Foundation

struct Surah: Codable, Identifiable, Hashable {
    let num: Int
    let name: String
    let verses: Int
    let id: String
}

struct Item: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let tag: String
    var date: String?
    var showAt: String?

    /// العناصر المجدولة في الموقع تبقى مخفية حتى يحين وقتها.
    var isDue: Bool {
        guard let showAt, let when = ISO8601DateFormatter().date(from: showAt) else { return true }
        return when <= Date()
    }
}

struct ItemGroup: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    var items: [Item]
}

struct Shelf: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    var groups: [ItemGroup]
    var count: Int { groups.reduce(0) { $0 + $1.items.count } }
    /// قسم معروض بلا مقاطع بعد: «قريبًا».
    var isSoon: Bool { count == 0 }
}

struct Dhikr: Codable, Identifiable, Hashable {
    let id: String
    let text: String
    let source: String
    let count: Int
}

struct AzkarSet: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let audio: String?
    let items: [Dhikr]
}

struct Catalog: Codable {
    var surahs: [Surah]
    var sections: [Shelf]
    var latest: [Item]
    var azkar: [AzkarSet]
    var audio: [String: String]
    /// أقسام تُعرض بكلمة «قريبًا» إلى أن يصل صوتها. تُدار من ملف المحتوى دون تحديث التطبيق.
    var soon: [String]?
    var en: [String: String]?

    /// يُبقي ما له صوت فقط، فلا تظهر بطاقة لا تعمل.
    func playable() -> Catalog {
        var copy = self
        func ok(_ id: String) -> Bool { audio[id].flatMap(URL.init(string:))?.scheme == "https" }
        copy.surahs = surahs.filter { ok($0.id) }
        copy.latest = latest.filter { ok($0.id) && $0.isDue }
        copy.sections = sections.map { section in
            var section = section
            section.groups = section.groups.map { group in
                var group = group
                group.items = group.items.filter { ok($0.id) && $0.isDue }
                return group
            }.filter { !$0.items.isEmpty }
            return section
        }.filter { !$0.groups.isEmpty || (soon ?? []).contains($0.id) }
        copy.sections = copy.sections.filter { !$0.isSoon } + copy.sections.filter(\.isSoon)
        return copy
    }
}

@MainActor
final class ContentStore: ObservableObject {
    static let shared = ContentStore()
    @Published private(set) var catalog: Catalog

    private static let remote = URL(string: "https://alnufaisqrn.com/content.json")!
    private static let cache = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("content.json")

    private init() {
        let bundled = Bundle.main.url(forResource: "content", withExtension: "json").flatMap { try? Data(contentsOf: $0) } ?? Data()
        let cached = try? Data(contentsOf: Self.cache)
        catalog = cached.flatMap(Self.decode) ?? Self.decode(bundled) ?? Catalog(surahs: [], sections: [], latest: [], azkar: [], audio: [:])
    }

    /// المحتوى الجديد يصل من الموقع دون تحديث التطبيق.
    func refresh() async {
        var request = URLRequest(url: Self.remote)
        request.cachePolicy = .reloadRevalidatingCacheData
        guard let (data, response) = try? await URLSession.shared.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200, let fresh = Self.decode(data), !fresh.surahs.isEmpty else { return }
        try? data.write(to: Self.cache, options: .atomic)
        catalog = fresh
    }

    private static func decode(_ data: Data) -> Catalog? {
        guard let all = try? JSONDecoder().decode(Catalog.self, from: data) else { return nil }
        Language.words = all.en ?? [:]
        #if DEBUG
        if ProcessInfo.processInfo.environment["NUFAIS_SHOW_ALL"] != nil { return all }
        #endif
        return all.playable()
    }

    // MARK: - المقاطع

    func track(id: String, title: String, tag: String) -> Track? {
        catalog.audio[id].map { Track(id: id, title: title, tag: tag, url: $0) }
    }

    func track(_ item: Item) -> Track? { track(id: item.id, title: item.title, tag: item.tag) }
    func track(_ surah: Surah) -> Track? { track(id: surah.id, title: "سورة " + surah.name, tag: "المصحف المرتل") }

    var allTracks: [Track] {
        var seen = Set<String>()
        let items = catalog.sections.flatMap { $0.groups.flatMap(\.items) }.compactMap(track)
        return (catalog.surahs.compactMap(track) + items).filter { seen.insert($0.id).inserted }
    }
}

struct Track: Codable, Identifiable, Hashable {
    let id: String
    let title: String
    let tag: String
    let url: String
    var isVideo: Bool { URL(string: url)?.pathExtension.lowercased() == "mp4" }
}

extension String {
    /// يحذف التشكيل ويوحّد الهمزات ليعمل البحث كما يكتب الناس.
    var searchKey: String {
        applyingTransform(.stripDiacritics, reverse: false)!
            .replacingOccurrences(of: "[أإآٱ]", with: "ا", options: .regularExpression)
            .replacingOccurrences(of: "ة", with: "ه")
            .replacingOccurrences(of: "ى", with: "ي")
            .lowercased()
    }

    func matches(_ query: String) -> Bool {
        let key = searchKey
        return query.searchKey.split(separator: " ").allSatisfy { key.contains($0) }
    }
}

extension Int {
    /// أرقام عربية في الواجهة العربية، و123 في الإنجليزية.
    var ar: String { String(self).arabicDigits }
}

extension String {
    var arabicDigits: String {
        Language.current == .en ? self : String(map { c in c.isASCII && c.isNumber ? Character(UnicodeScalar(0x0660 + UInt32(c.wholeNumberValue!))!) : c })
    }
}

func clock(_ seconds: Double) -> String {
    let s = Int(max(0, seconds.isFinite ? seconds : 0))
    let text = s >= 3600 ? String(format: "%d:%02d:%02d", s / 3600, s / 60 % 60, s % 60) : String(format: "%d:%02d", s / 60, s % 60)
    return text.arabicDigits
}
