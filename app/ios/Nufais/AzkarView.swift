import SwiftUI

struct AzkarView: View {
    @ObservedObject private var store = ContentStore.shared
    @ObservedObject private var library = Library.shared
    @ObservedObject private var router = Router.shared
    @AppStorage("azkarSize") private var size = 24.0

    private var set: AzkarSet? { store.catalog.azkar.first { $0.id == router.azkar } ?? store.catalog.azkar.first }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 16) {
                        Picker(L("وقت الذكر", "Adhkar time"), selection: $router.azkar) {
                            ForEach(store.catalog.azkar) { Text($0.title.tr).tag($0.id) }
                        }
                        .pickerStyle(.segmented)
                        .id("top")
                        if let set {
                            header(set)
                            ForEach(set.items) { DhikrCard(dhikr: $0, size: size) }
                        }
                    }
                    .padding(20)
                }
                .onChange(of: router.azkar) { _ in proxy.scrollTo("top", anchor: .top) }
            }
            .background(Color.paper)
            .navigationTitle(set?.fullTitle ?? L("الأذكار", "Adhkar"))
            .toolbar {
                Menu {
                    Button { size = min(36, size + 3) } label: { Label(L("تكبير الخط", "Larger text"), systemImage: "plus.magnifyingglass") }.disabled(size >= 36)
                    Button { size = max(18, size - 3) } label: { Label(L("تصغير الخط", "Smaller text"), systemImage: "minus.magnifyingglass") }.disabled(size <= 18)
                    if let set { Button { library.reset(set) } label: { Label(L("إعادة العدّ من البداية", "Restart the count"), systemImage: "arrow.counterclockwise") } }
                } label: { Image(systemName: "textformat.size") }
                .accessibilityLabel(L("خيارات الأذكار", "Adhkar options"))
            }
            .miniPlayer()
        }
    }

    private func header(_ set: AzkarSet) -> some View {
        let done = library.done(set)
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(done == set.items.count ? L("أتممتها اليوم، تقبّل الله منك", "Completed today. May Allah accept it from you") : L("\(done.ar) من \(set.items.count.ar)", "\(done.ar) of \(set.items.count.ar)")).font(.medium()).foregroundStyle(Color.ink)
                Spacer()
                if let id = set.audio, let track = store.track(id: id, title: set.arabicTitle, tag: "بصوت الشيخ") {
                    Button { Player.shared.play([track], at: id) } label: { Label(L("استمع", "Listen"), systemImage: "play.fill").font(.bold(14, .subheadline)) }.frame(minHeight: 44)
                }
            }
            ProgressView(value: Double(done), total: Double(set.items.count)).tint(.emerald)
        }
    }
}

struct DhikrCard: View {
    let dhikr: Dhikr
    let size: Double
    @ObservedObject private var library = Library.shared

    var body: some View {
        let left = library.remaining(dhikr)
        Button { library.count(dhikr) } label: {
            VStack(spacing: 16) {
                Text(dhikr.text).font(.quran(size)).lineSpacing(size * 0.35).foregroundStyle(Color.ink)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 12) {
                    Text(dhikr.source.tr).font(.body(14, .subheadline)).foregroundStyle(Color.faded).multilineTextAlignment(.leading)
                    Spacer()
                    ZStack {
                        Circle().stroke(Color.line, lineWidth: 3)
                        Circle().trim(from: 0, to: 1 - Double(left) / Double(max(1, dhikr.count))).stroke(Color.emerald, style: StrokeStyle(lineWidth: 3, lineCap: .round)).rotationEffect(.degrees(-90))
                        if left == 0 { Image(systemName: "checkmark").font(.system(size: 18, weight: .bold)).foregroundStyle(Color.emerald) }
                        else { Text(left.ar).font(.custom("IBMPlexSansArabic-Bold", fixedSize: 18)).foregroundStyle(Color.goldText) }
                    }
                    .frame(width: 52, height: 52)
                }
            }
            .padding(20)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
            .opacity(left == 0 ? 0.6 : 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(dhikr.text)
        .accessibilityValue(left == 0 ? L("اكتمل", "Completed") : L("بقي \(left)", "\(left) left"))
        .accessibilityHint(L("اضغط للعدّ", "Tap to count"))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { library.count(dhikr) }
    }
}
