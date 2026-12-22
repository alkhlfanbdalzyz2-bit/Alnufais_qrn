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
            (!onlySaved || downloads.isSaved(surah.id)) && (query.isEmpty || surah.name.matches(query) || String(surah.num) == query || surah.num.ar == query)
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
                        TrackRow(track: track, queue: all, title: "سورة " + surah.name, detail: "\(surah.verses.ar) \(surah.verses.versesWord)") {
                            StarNumber(number: surah.num, done: library.listened.contains(surah.id))
                        }
                        .plainRow()
                    }
                }
                if surahs.isEmpty {
                    EmptyNote(icon: onlySaved ? "arrow.down.circle" : "magnifyingglass", title: onlySaved ? "لا توجد سور محمّلة" : "لا نتائج", note: onlySaved ? "نزّل أي سورة من قائمة خياراتها لتستمع إليها دون إنترنت." : "جرّب اسم سورة أخرى أو رقمها.")
                        .listRowBackground(Color.clear).listRowSeparator(.hidden)
                }
            }
            .plainList()
            .navigationTitle("المصحف المرتل")
            .searchable(text: $query, prompt: "اسم السورة أو رقمها")
            .toolbar {
                Button { onlySaved.toggle() } label: { Image(systemName: onlySaved ? "arrow.down.circle.fill" : "arrow.down.circle") }
                    .accessibilityLabel(onlySaved ? "عرض كل السور" : "عرض السور المحمّلة فقط")
            }
            .confirmationDialog("هل تريد بدء ختمة جديدة؟", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("بدء ختمة جديدة", role: .destructive) { library.resetListened() }
                Button("إلغاء", role: .cancel) {}
            } message: { Text("ستُمسح علامات السور التي استمعت إليها.") }
            .miniPlayer()
        }
    }

    private var progress: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("ختمة الاستماع").font(.bold()).foregroundStyle(Color.ink)
                Spacer()
                Text("\(done.ar) من \(store.catalog.surahs.count.ar)").font(.body(14, .subheadline)).foregroundStyle(Color.faded)
                if done > 0 {
                    Button("من جديد") { confirmReset = true }.font(.medium(14, .subheadline)).foregroundStyle(Color.goldText).buttonStyle(.borderless).frame(minHeight: 44)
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
        let r = self % 100
        return self == 1 ? "مقطع واحد" : self == 2 ? "مقطعان" : ar + ((3...10).contains(r) ? " مقاطع" : r >= 11 ? " مقطعًا" : " مقطع")
    }

    var versesWord: String {
        let r = self % 100
        return (3...10).contains(r) ? "آيات" : r >= 11 ? "آية" : "آية"
    }
}
