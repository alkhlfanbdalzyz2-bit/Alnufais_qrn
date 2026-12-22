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
        UIView.appearance().semanticContentAttribute = .forceRightToLeft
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

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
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
            HomeView().tabItem { Label("الرئيسية", systemImage: "house") }.tag(Tab.home)
            MushafView().tabItem { Label("المصحف", systemImage: "book.closed") }.tag(Tab.mushaf)
            RecitationsView().tabItem { Label("التلاوات", systemImage: "waveform") }.tag(Tab.recitations)
            AzkarView().tabItem { Label("الأذكار", systemImage: "sun.max") }.tag(Tab.azkar)
            LibraryView().tabItem { Label("مكتبتي", systemImage: "star") }.tag(Tab.library)
        }
        .sheet(isPresented: $router.showPlayer) {
            PlayerView()
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "ar"))
        }
        .alert("تنبيه", isPresented: message) { Button("حسنًا", role: .cancel) {} } message: { Text(player.error ?? downloads.error ?? "") }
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
    static func run() {
        let env = ProcessInfo.processInfo.environment, store = ContentStore.shared, player = Player.shared
        if let tab = env["NUFAIS_TAB"].flatMap(Tab.init) { Router.shared.tab = tab }
        if let id = env["NUFAIS_SHELF"], let shelf = store.catalog.sections.first(where: { $0.id == id }) { Router.shared.recitationsPath = [shelf] }
        if let page = env["NUFAIS_PAGE"].flatMap(LibraryPage.init) { Router.shared.libraryPath = [page] }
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
}
#endif
