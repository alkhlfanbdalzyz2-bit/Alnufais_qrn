import SwiftUI

struct HomeView: View {
    @ObservedObject private var store = ContentStore.shared
    @ObservedObject private var player = Player.shared
    @ObservedObject private var router = Router.shared
    @ObservedObject private var library = Library.shared
    @Environment(\.colorScheme) private var scheme

    private var latest: [Track] { store.catalog.latest.compactMap(store.track) }

    /// الذكر المناسب للوقت الآن.
    private var azkarNow: AzkarSet? {
        let hour = Calendar.current.component(.hour, from: Date())
        let id = (4..<12).contains(hour) ? "sabah" : (15..<20).contains(hour) ? "masa" : hour >= 20 || hour < 4 ? "nawm" : "salah"
        return store.catalog.azkar.first { $0.id == id }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 32) {
                    hero
                    VStack(spacing: 32) {
                        if let track = player.current { resumeCard(track) }
                        if let set = azkarNow { azkarCard(set) }
                        if !latest.isEmpty { latestList }
                        if !store.catalog.sections.isEmpty { shelves }
                    }
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 32)
            }
            .background(Color.paper)
            .ignoresSafeArea(edges: .top)
            .toolbar(.hidden, for: .navigationBar)
            .miniPlayer()
        }
    }

    /// رأس أخضر داكن في المظهرين: الثوب الأبيض يذوب في الخلفية الفاتحة. وحافة الصورة المقصوصة تلاصق حافة الشاشة.
    private var hero: some View {
        VStack(alignment: .leading, spacing: 4) {
            Spacer()
            Text(L("الشيخ", "Sheikh")).font(.medium(18, .title3)).foregroundStyle(Color.goldText)
            Text(L("أحمد النفيس", "Ahmad Alnufais")).font(.title(40, .largeTitle)).foregroundStyle(Color.ivory).minimumScaleFactor(0.7).lineLimit(1)
            Button {
                if let first = latest.first { player.play(latest, at: first.id) } else { router.tab = .mushaf }
            } label: {
                Label(latest.isEmpty ? L("افتح المصحف", "Open the Quran") : L("استمع للجديد", "Play the latest"), systemImage: latest.isEmpty ? "book.closed" : "play.fill")
            }
            .buttonStyle(GoldButton())
            .padding(.top, 12)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, scheme == .dark ? 0 : 24)
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: scheme == .dark ? 540 : 564)
        .background(alignment: Language.current == .ar ? .topLeading : .topTrailing) { // حافة الصورة المقصوصة دائمًا على يمين الشاشة
            Image("Sheikh").resizable().frame(width: 460, height: 460)
                .mask(LinearGradient(stops: [.init(color: .black, location: 0.6), .init(color: .clear, location: 0.95)], startPoint: .top, endPoint: .bottom))
                .accessibilityHidden(true)
        }
        .background(alignment: .top) {
            ZStack {
                ForEach([1.0, 0.72, 0.46], id: \.self) { scale in EightStar().stroke(Color.gold.opacity(0.35), lineWidth: 1).scaleEffect(scale) }
            }
            .frame(width: 460, height: 460)
            .offset(y: 20)
            .accessibilityHidden(true)
        }
        .background(LinearGradient(colors: [Color(red: 0.09, green: 0.29, blue: 0.22), .pine, scheme == .dark ? .paper : Color(red: 0.045, green: 0.15, blue: 0.115)], startPoint: .top, endPoint: .bottom))
        .clipShape(UnevenRoundedRectangle(bottomLeadingRadius: scheme == .dark ? 0 : 28, bottomTrailingRadius: scheme == .dark ? 0 : 28))
        .overlay(alignment: Language.current == .ar ? .topTrailing : .topLeading) {
            LanguageButton()
                .buttonStyle(.plain)
                .foregroundStyle(Color.ivory)
                .padding(.horizontal, 14)
                .frame(minHeight: 44)
                .background(Color.pine.opacity(0.7), in: Capsule())
                .overlay(Capsule().stroke(Color.gold.opacity(0.5)))
                .padding(.top, 62).padding(.horizontal, 20)
        }
        .environment(\.colorScheme, .dark)
    }

    private func resumeCard(_ track: Track) -> some View {
        HStack(spacing: 16) {
            Button { router.showPlayer = true } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(player.isPlaying ? L("تستمع الآن", "Now playing") : L("أكمل من حيث توقفت", "Continue where you stopped")).font(.body(14, .subheadline)).foregroundStyle(Color.faded)
                    Text(track.title.tr).font(.bold(18, .headline)).foregroundStyle(Color.ink)
                    ClockText(clock: player.clock)
                }
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            PlayButton(size: 52)
        }
        .padding(16)
        .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
    }

    private func azkarCard(_ set: AzkarSet) -> some View {
        Button {
            router.azkar = set.id
            router.tab = .azkar
        } label: {
            HStack(spacing: 16) {
                Image(systemName: set.icon).font(.system(size: 24)).foregroundStyle(Color.goldText).frame(width: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(set.fullTitle).font(.bold(18, .headline)).foregroundStyle(Color.ink)
                    Text(library.done(set) == set.items.count ? L("أتممتها اليوم", "Completed today") : L("\(library.done(set).ar) من \(set.items.count.ar)", "\(library.done(set).ar) of \(set.items.count.ar)")).font(.body(14, .subheadline)).foregroundStyle(Color.faded)
                }
                Spacer()
                Image(systemName: "chevron.forward").font(.system(size: 14, weight: .semibold)).foregroundStyle(Color.faded)
            }
            .padding(.vertical, 16)
            .overlay(alignment: .top) { Rectangle().fill(Color.line).frame(height: 1) }
            .overlay(alignment: .bottom) { Rectangle().fill(Color.line).frame(height: 1) }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var latestList: some View {
        VStack(spacing: 8) {
            SectionTitle(L("جديد الشيخ", "Latest"))
            VStack(spacing: 0) {
                ForEach(latest.prefix(5)) { track in
                    TrackRow(track: track, queue: latest) { EmptyView() }
                    if track.id != latest.prefix(5).last?.id { Divider().overlay(Color.line) }
                }
            }
        }
    }

    private var shelves: some View {
        VStack(spacing: 16) {
            SectionTitle(L("الأقسام", "Sections"))
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(store.catalog.sections) { shelf in
                    if shelf.isSoon { ShelfTile(shelf: shelf) } else {
                        Button {
                            router.recitationsPath = [shelf]
                            router.tab = .recitations
                        } label: { ShelfTile(shelf: shelf) }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}

struct ShelfTile: View {
    let shelf: Shelf
    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Spacer()
            Text(shelf.title.tr).font(.bold(18, .headline)).foregroundStyle(shelf.isSoon ? Color.faded : Color.ivory)
            Text(shelf.isSoon ? L("قريبًا", "Coming soon") : shelf.count.clips).font(shelf.isSoon ? .bold(14, .subheadline) : .body(14, .subheadline)).foregroundStyle(shelf.isSoon ? Color.goldText : Color.ivory.opacity(0.75))
        }
        .multilineTextAlignment(.leading)
        .frame(maxWidth: .infinity, minHeight: 112, alignment: .leading)
        .padding(16)
        .background(alignment: .topTrailing) {
            EightStar().stroke(Color.gold.opacity(shelf.isSoon ? 0.25 : 0.5), lineWidth: 1).frame(width: 110, height: 110).offset(x: -34, y: -34).accessibilityHidden(true)
        }
        .background(shelf.isSoon ? Color.card : Color.pine)
        .clipShape(RoundedRectangle(cornerRadius: 16))
        .accessibilityElement(children: .combine)
    }
}

struct ClockText: View {
    @ObservedObject var clock: PlayerClock
    var body: some View {
        if clock.duration > 0 {
            Text(L("\(Nufais.clock(clock.position)) من \(Nufais.clock(clock.duration))", "\(Nufais.clock(clock.position)) of \(Nufais.clock(clock.duration))")).font(.body(14, .subheadline)).monospacedDigit().foregroundStyle(Color.faded)
        }
    }
}

extension AzkarSet {
    var arabicTitle: String { id == "salah" ? "الأذكار بعد الصلاة" : "أذكار " + title }
    var fullTitle: String { arabicTitle.tr }
    var icon: String { ["sabah": "sun.max", "masa": "sunset", "nawm": "moon.stars"][id] ?? "hands.sparkles" }
}
