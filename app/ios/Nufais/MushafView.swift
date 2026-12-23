import SwiftUI

struct MushafView: View {
    @ObservedObject private var store = ContentStore.shared
    @ObservedObject private var library = Library.shared
    @ObservedObject private var downloads = Downloads.shared
    @State private var query = ""
    @State private var onlySaved = false
    @State private var confirmReset = false

    private var surahs: [Surah] {
        store.catalog.surahs.filter { surah in
            (!onlySaved || downloads.isSaved(surah.id)) && (query.isEmpty || (surah.name + " " + ("سورة " + surah.name).tr).matches(query) || String(surah.num) == query || surah.num.ar == query)
        }
    }
    private var queue: [Track] { store.catalog.surahs.compactMap(store.track) }
    private var done: Int { store.catalog.surahs.filter { library.listened.contains($0.id) }.count }

    var body: some View {
        NavigationStack {
            let all = queue
            List {
                if query.isEmpty, !onlySaved, !store.catalog.surahs.isEmpty { progress.plainRow() }
                ForEach(surahs) { surah in
                    if let track = store.track(surah) {
                        TrackRow(track: track, queue: all, title: ("سورة " + surah.name).tr, detail: "\(surah.verses.ar) \(surah.verses.versesWord)") {
                            StarNumber(number: surah.num, done: library.listened.contains(surah.id))
                        }
                        .plainRow()
                    }
                }
                if surahs.isEmpty {
                    EmptyNote(icon: onlySaved ? "arrow.down.circle" : "magnifyingglass", title: onlySaved ? L("لا توجد سور محمّلة", "No downloaded surahs") : L("لا نتائج", "No results"), note: onlySaved ? L("نزّل أي سورة من قائمة خياراتها لتستمع إليها دون إنترنت.", "Download any surah from its options menu to play it without internet.") : L("جرّب اسم سورة أخرى أو رقمها.", "Try another surah name or number."))
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                }
            }
            .plainList()
            .navigationTitle("المصحف المرتل".tr)
            .searchable(text: $query, prompt: L("اسم السورة أو رقمها", "Surah name or number"))
            .toolbar {
                Button { onlySaved.toggle() } label: { Image(systemName: onlySaved ? "arrow.down.circle.fill" : "arrow.down.circle") }
                    .accessibilityLabel(onlySaved ? L("عرض كل السور", "Show all surahs") : L("عرض السور المحمّلة فقط", "Show downloaded surahs only"))
            }
            .confirmationDialog(L("هل تريد بدء ختمة جديدة؟", "Start a new khatmah?"), isPresented: $confirmReset, titleVisibility: .visible) {
                Button(L("بدء ختمة جديدة", "Start a new khatmah"), role: .destructive) { library.resetListened() }
                Button(L("إلغاء", "Cancel"), role: .cancel) {}
            } message: { Text(L("ستُمسح علامات السور التي استمعت إليها.", "The marks on the surahs you have heard will be cleared.")) }
            .miniPlayer()
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L("ختمة الاستماع", "Listening khatmah")).font(.bold()).foregroundStyle(Color.ink)
                Spacer()
                Text(L("\(done.ar) من \(store.catalog.surahs.count.ar)", "\(done.ar) of \(store.catalog.surahs.count.ar)")).font(.body(14, .subheadline)).foregroundStyle(Color.faded)
                if done > 0 {
                    Button(L("من جديد", "Start over")) { confirmReset = true }.font(.medium(14, .subheadline)).foregroundStyle(Color.goldText).buttonStyle(.borderless).frame(minHeight: 44)
                }
            }
            ProgressView(value: Double(done), total: Double(max(1, store.catalog.surahs.count))).tint(.emerald)
        }
        .padding(.vertical, 12)
        .padding(.trailing, 8)
    }
}

extension Int {
    /// «٣ مقاطع»، «٤١ مقطعًا»، «١٠٠ مقطع».
    var clips: String {
        if Language.current == .en { return self == 1 ? "1 recording" : "\(self) recordings" }
        let r = self % 100
        return self == 1 ? "مقطع واحد" : self == 2 ? "مقطعان" : ar + ((3...10).contains(r) ? " مقاطع" : r >= 11 ? " مقطعًا" : " مقطع")
    }

    var versesWord: String {
        if Language.current == .en { return self == 1 ? "verse" : "verses" }
        let r = self % 100
        return (3...10).contains(r) ? "آيات" : r >= 11 ? "آية" : "آية"
    }
}
