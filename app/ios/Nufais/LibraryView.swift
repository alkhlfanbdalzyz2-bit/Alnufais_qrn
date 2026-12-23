import SwiftUI

enum LibraryPage: String, Hashable { case downloads, reminders, about }

struct LibraryView: View {
    @ObservedObject private var library = Library.shared
    @ObservedObject private var downloads = Downloads.shared
    @ObservedObject private var router = Router.shared
    @AppStorage("appearance") private var appearance = Appearance.dark

    var body: some View {
        NavigationStack(path: $router.libraryPath) {
            List {
                Section {
                    link(.downloads, L("تنزيلاتي", "Downloads"), "arrow.down.circle", downloads.tracks.isEmpty ? "" : downloads.tracks.count.ar)
                    link(.reminders, L("التذكيرات", "Reminders"), "bell", "")
                    HStack(spacing: 12) {
                        Label { Text(L("المظهر", "Appearance")) } icon: { Image(systemName: "circle.lefthalf.filled").foregroundStyle(Color.goldText) }.font(.medium())
                        Spacer()
                        Picker(L("المظهر", "Appearance"), selection: $appearance) { ForEach(Appearance.allCases) { Text($0.title).tag($0) } }.labelsHidden()
                    }
                    HStack {
                        Label { Text(L("اللغة", "Language")) } icon: { Image(systemName: "globe").foregroundStyle(Color.goldText) }.font(.medium())
                        Spacer()
                        LanguageButton().labelStyle(.titleOnly).buttonStyle(.borderless).foregroundStyle(Color.goldText)
                    }
                    .frame(minHeight: 32)
                    link(.about, L("عن الشيخ والتطبيق", "About"), "info.circle", "")
                }
                .listRowBackground(Color.card).foregroundStyle(Color.ink)
                Section {
                    ForEach(library.favourites) { track in
                        TrackRow(track: track, queue: library.favourites) { EmptyView() }.plainRow()
                    }
                    if library.favourites.isEmpty {
                        EmptyNote(icon: "star", title: L("لا توجد مفضلة بعد", "No favourites yet"), note: L("اضغط النجمة في المشغّل لتجد التلاوة هنا.", "Tap the star in the player to keep a recitation here.")).listRowBackground(Color.clear).listRowSeparator(.hidden)
                    }
                } header: { SectionTitle(L("المفضلة", "Favourites")).textCase(nil).padding(.vertical, 8) }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle(L("مكتبتي", "Library"))
            .navigationDestination(for: LibraryPage.self) { page in
                switch page {
                case .downloads: DownloadsView()
                case .reminders: RemindersView()
                case .about: AboutView()
                }
            }
            .miniPlayer()
        }
    }

    private func link(_ page: LibraryPage, _ title: String, _ icon: String, _ value: String) -> some View {
        NavigationLink(value: page) {
            HStack {
                Label { Text(title) } icon: { Image(systemName: icon).foregroundStyle(Color.goldText) }.font(.medium())
                Spacer()
                Text(value).font(.body()).foregroundStyle(Color.faded)
            }
            .frame(minHeight: 32)
        }
    }
}

struct DownloadsView: View {
    @ObservedObject private var downloads = Downloads.shared
    var body: some View {
        List {
            if downloads.tracks.isEmpty, downloads.progress.isEmpty {
                EmptyNote(icon: "arrow.down.circle", title: L("لا توجد تنزيلات", "No downloads"), note: L("نزّل أي تلاوة من قائمة خياراتها، وستعمل هنا دون إنترنت.", "Download any recitation from its options menu to play it here without internet.")).listRowBackground(Color.clear).listRowSeparator(.hidden)
            } else {
                Text(downloads.progress.isEmpty ? L("المساحة المستخدمة: \(downloads.size.arabicDigits)", "Storage used: \(downloads.size)") : L("جاري تنزيل \(downloads.progress.count.ar)", "Downloading \(downloads.progress.count.ar)")).font(.body(14, .subheadline)).foregroundStyle(Color.faded).padding(.vertical, 8).plainRow()
            }
            ForEach(downloads.tracks) { track in TrackRow(track: track, queue: downloads.tracks) { EmptyView() }.plainRow() }
                .onDelete { offsets in offsets.map { downloads.tracks[$0].id }.forEach(downloads.remove) }
        }
        .plainList()
        .navigationTitle(L("تنزيلاتي", "Downloads"))
        .navigationBarTitleDisplayMode(.inline)
        .miniPlayer()
    }
}

struct RemindersView: View {
    @ObservedObject private var reminders = Reminders.shared
    @Environment(\.openURL) private var openURL

    var body: some View {
        List {
            Section {
                ForEach(reminders.list) { item in
                    HStack(spacing: 12) {
                        Text(item.title).font(.medium()).foregroundStyle(Color.ink).frame(maxWidth: .infinity, alignment: .leading)
                        DatePicker(L("وقت \(item.title)", "\(item.title) time"), selection: time(item), displayedComponents: .hourAndMinute).labelsHidden()
                        Toggle(item.title, isOn: Binding(get: { item.isOn }, set: { on in Task { await reminders.setOn(item.id, on) } })).labelsHidden().tint(.emerald)
                    }
                    .padding(.vertical, 6)
                }
            } footer: { Text(L("يصلك التذكير في وقته حتى دون إنترنت.", "Reminders arrive on time, even without internet.")).font(.body(14, .footnote)).foregroundStyle(Color.faded) }
            .listRowBackground(Color.card)
        }
        .scrollContentBackground(.hidden)
        .background(Color.paper)
        .navigationTitle(L("التذكيرات", "Reminders"))
        .navigationBarTitleDisplayMode(.inline)
        .alert(L("الإشعارات متوقفة", "Notifications are off"), isPresented: $reminders.denied) {
            Button(L("فتح الإعدادات", "Open Settings")) { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
            Button(L("إلغاء", "Cancel"), role: .cancel) {}
        } message: { Text(L("اسمح للتطبيق بالإشعارات من الإعدادات ليصلك التذكير.", "Allow notifications in Settings to receive reminders.")) }
        .miniPlayer()
    }

    private func time(_ item: Reminder) -> Binding<Date> {
        Binding(
            get: { Calendar.current.date(from: DateComponents(year: 2026, month: 1, day: 1, hour: item.hour, minute: item.minute)) ?? Date() },
            set: { date in Task { await reminders.setTime(item.id, date) } }
        )
    }
}

struct AboutView: View {
    private let links = [(L("إكس", "X"), "https://x.com/ahmad_alnufais"), (L("يوتيوب", "YouTube"), "https://youtube.com/@ahmad_alnufais"), (L("إنستغرام", "Instagram"), "https://www.instagram.com/ahmad_alnufais"), (L("تيليغرام", "Telegram"), "https://t.me/ahmad_alnufais")]

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text(L("الشيخ أحمد النفيس", "Sheikh Ahmad Alnufais")).font(.title(24, .title2))
                    Text(verbatim: Language.current == .ar ? "Sheikh Ahmad Alnufais" : "الشيخ أحمد النفيس").font(.body()).foregroundStyle(Color.faded)
                    Text(L("الشيخ أحمد عبدالعزيز النفيس إمام مسجد الدولة الكبير، دولة الكويت وإمام جامع المزيني منطقة أبو فطيرة.", "Sheikh Ahmad Abdulaziz Alnufais is an imam of the Grand Mosque of Kuwait and the imam of Al-Muzaini Mosque in Abu Ftaira.")).font(.body()).lineSpacing(6).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.card)
            Section { ForEach(links, id: \.1) { row($0.0, $0.1) } } header: { header(L("حسابات الشيخ", "The Sheikh’s accounts")) }.listRowBackground(Color.card)
            Section {
                row(L("تواصل معنا", "Contact us"), "https://www.instagram.com/alnufais_qrn/")
                row(L("الموقع", "Website"), "https://alnufaisqrn.com")
                row(L("سياسة الخصوصية", "Privacy policy"), L("https://alnufaisqrn.com/privacy.html", "https://alnufaisqrn.com/privacy.html#en"))
            } header: { header(L("التطبيق", "The app")) }
            .listRowBackground(Color.card)
        }
        .foregroundStyle(Color.ink)
        .scrollContentBackground(.hidden)
        .background(Color.paper)
        .navigationTitle(L("عن الشيخ والتطبيق", "About"))
        .navigationBarTitleDisplayMode(.inline)
        .miniPlayer()
    }

    private func header(_ text: String) -> some View { Text(text).font(.bold(14, .subheadline)).foregroundStyle(Color.goldText) }

    private func row(_ title: String, _ url: String) -> some View {
        Link(destination: URL(string: url)!) {
            HStack {
                Text(title).font(.medium())
                Spacer()
                Image(systemName: "arrow.up.forward").font(.system(size: 14)).foregroundStyle(Color.faded)
            }
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
    }
}
