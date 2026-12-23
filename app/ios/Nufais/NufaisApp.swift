import SwiftUI
import UserNotifications

enum Tab: String { case home, mushaf, recitations, azkar, library }

@MainActor
final class Router: ObservableObject {
    static let shared = Router()
    @Published var tab = Tab.home
    @Published var azkar = "sabah"
    @Published var showPlayer = false
    @Published var recitationsPath: [Shelf] = []
    @Published var libraryPath: [LibraryPage] = []

    func open(reminder id: String) {
        showPlayer = false
        if id == "kahf" { tab = .mushaf } else { azkar = id; tab = .azkar }
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions options: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        Language.applyToUIKit()
        let bar = UINavigationBar.appearance(), ink = UIColor(Color.ink)
        if let large = UIFont(name: "Alexandria-Bold", size: 30), let small = UIFont(name: "Alexandria-Bold", size: 17) {
            bar.largeTitleTextAttributes = [.font: large, .foregroundColor: ink]
            bar.titleTextAttributes = [.font: small, .foregroundColor: ink]
        }
        if let font = UIFont(name: "IBMPlexSansArabic-Medium", size: 14) {
            UISegmentedControl.appearance().setTitleTextAttributes([.font: font], for: .normal)
        }
        _ = Downloads.shared
        return true
    }

    func application(_ application: UIApplication, handleEventsForBackgroundURLSession identifier: String, completionHandler: @escaping () -> Void) {
        Downloads.shared.backgroundDone = completionHandler
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse) async {
        let id = response.notification.request.identifier
        await MainActor.run { Router.shared.open(reminder: id) }
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}

@main
struct NufaisApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    @AppStorage("appearance") private var appearance = Appearance.dark
    @AppStorage("language") private var language = Language.ar.rawValue

    var body: some Scene {
        WindowGroup {
            RootView()
                .id(language) // تُبنى الشاشات من جديد عند تغيير اللغة
                .environment(\.layoutDirection, Language.current.direction)
                .environment(\.locale, Language.current.locale)
                .preferredColorScheme(appearance.scheme)
                .tint(.goldText)
        }
    }
}

struct RootView: View {
    @ObservedObject private var router = Router.shared
    @ObservedObject private var player = Player.shared
    @ObservedObject private var downloads = Downloads.shared
    @Environment(\.scenePhase) private var phase

    var body: some View {
        TabView(selection: $router.tab) {
            HomeView().tabItem { Label(L("الرئيسية", "Home"), systemImage: "house") }.tag(Tab.home)
            MushafView().tabItem { Label(L("المصحف", "Quran"), systemImage: "book.closed") }.tag(Tab.mushaf)
            RecitationsView().tabItem { Label(L("التلاوات", "Recitations"), systemImage: "waveform") }.tag(Tab.recitations)
            AzkarView().tabItem { Label(L("الأذكار", "Adhkar"), systemImage: "sun.max") }.tag(Tab.azkar)
            LibraryView().tabItem { Label(L("مكتبتي", "Library"), systemImage: "star") }.tag(Tab.library)
        }
        .sheet(isPresented: $router.showPlayer) {
            PlayerView()
                .environment(\.layoutDirection, Language.current.direction)
                .environment(\.locale, Language.current.locale)
        }
        .alert(L("تنبيه", "Notice"), isPresented: message) { Button(L("حسنًا", "OK"), role: .cancel) {} } message: { Text(player.error ?? downloads.error ?? "") }
        .task { await ContentStore.shared.refresh() }
        .onChange(of: phase) { value in
            guard value == .active else { return }
            Library.shared.startAzkarDay()
            Task { await ContentStore.shared.refresh() }
        }
        #if DEBUG
        .onAppear(perform: TestHooks.run)
        #endif
    }

    private var message: Binding<Bool> {
        Binding(get: { (player.error ?? downloads.error) != nil }, set: { if !$0 { player.error = nil; downloads.error = nil } })
    }
}

#if DEBUG
/// للاختبار الآلي ولقطات الشاشة فقط، ولا يدخل في نسخة المتجر.
@MainActor
enum TestHooks {
    private static var started = false
    static func run() {
        guard !started else { return }
        started = true
        let env = ProcessInfo.processInfo.environment, store = ContentStore.shared, player = Player.shared
        if let tab = env["NUFAIS_TAB"].flatMap(Tab.init) { Router.shared.tab = tab }
        if let id = env["NUFAIS_SHELF"], let shelf = store.catalog.sections.first(where: { $0.id == id }) { Router.shared.recitationsPath = [shelf] }
        if let page = env["NUFAIS_PAGE"].flatMap(LibraryPage.init) { Router.shared.libraryPath = [page] }
        if env["NUFAIS_TOUR"] != nil { Task { await tour() } }
        if env["NUFAIS_SWITCH"] != nil { DispatchQueue.main.asyncAfter(deadline: .now() + 4) { Language.use(Language.current.other) } }
        if let id = env["NUFAIS_AZKAR"] { Router.shared.azkar = id }
        if let url = env["NUFAIS_PLAY"] {
            let tracks = url.split(separator: ",").enumerated().map { Track(id: "test\($0.offset)", title: "سورة الكافرون", tag: "المصحف المرتل", url: String($0.element)) }
            player.play(tracks, at: tracks[0].id)
            if env["NUFAIS_DOWNLOAD"] != nil { Downloads.shared.start(tracks[0]) }
        }
        if env["NUFAIS_SAVED"] != nil, let track = Downloads.shared.tracks.first { player.play([track], at: track.id) }
        if env["NUFAIS_PLAYER"] != nil { Router.shared.showPlayer = true }
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in Task { @MainActor in
            let player = Player.shared, clock = player.clock
            print("NTEST t=\(Int(Date().timeIntervalSince1970)) playing=\(player.isPlaying) loading=\(player.isLoading) index=\(player.index) pos=\(clock.position) dur=\(clock.duration) saved=\(Downloads.shared.tracks.count) error=\(player.lastError.map { "\($0)" } ?? "-") dl=\(Downloads.shared.error ?? "-")")
            fflush(stdout)
        } }
    }

    /// جولة مصوّرة على الشاشات لمعاينة التطبيق.
    private static func tour() async {
        let router = Router.shared, store = ContentStore.shared, player = Player.shared
        func wait(_ seconds: Double) async { try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000)) }
        await wait(5)
        router.tab = .mushaf
        await wait(4)
        let surahs = store.catalog.surahs.compactMap(store.track)
        if let track = surahs.dropFirst(35).first { player.play(surahs, at: track.id) }
        await wait(3)
        router.showPlayer = true
        await wait(9)
        router.showPlayer = false
        await wait(1.5)
        router.tab = .recitations
        await wait(3)
        if let shelf = store.catalog.sections.first(where: { $0.id == "ramadan" }) { router.recitationsPath = [shelf] }
        await wait(4)
        router.tab = .azkar
        await wait(2)
        if let dhikr = store.catalog.azkar.first(where: { $0.id == router.azkar })?.items.first { Library.shared.count(dhikr) }
        await wait(3)
        router.tab = .library
        await wait(3)
        router.tab = .home
        await wait(2)
        Language.use(.en)
        await wait(4)
        router.tab = .mushaf
        await wait(4)
        router.tab = .home
    }
}
#endif
