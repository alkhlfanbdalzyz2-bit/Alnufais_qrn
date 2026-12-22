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
                    link(.downloads, "تنزيلاتي", "arrow.down.circle", downloads.tracks.isEmpty ? "" : downloads.tracks.count.ar)
                    link(.reminders, "التذكيرات", "bell", "")
                    HStack(spacing: 12) {
                        Label { Text("المظهر") } icon: { Image(systemName: "circle.lefthalf.filled").foregroundStyle(Color.goldText) }.font(.medium())
                        Spacer()
                        Picker("المظهر", selection: $appearance) { ForEach(Appearance.allCases) { Text($0.title).tag($0) } }.labelsHidden()
                    }
                    link(.about, "عن الشيخ والتطبيق", "info.circle", "")
                }
                .listRowBackground(Color.card).foregroundStyle(Color.ink)
                Section {
                    ForEach(library.favourites) { track in
                        TrackRow(track: track, queue: library.favourites) { EmptyView() }.plainRow()
                    }
                    if library.favourites.isEmpty {
                        EmptyNote(icon: "star", title: "لا توجد مفضلة بعد", note: "اضغط النجمة في المشغّل لتجد التلاوة هنا.").listRowBackground(Color.clear).listRowSeparator(.hidden)
                    }
                } header: { SectionTitle("المفضلة").textCase(nil).padding(.vertical, 8) }
            }
            .listStyle(.insetGrouped)
            .scrollContentBackground(.hidden)
            .background(Color.paper)
            .navigationTitle("مكتبتي")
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
                EmptyNote(icon: "arrow.down.circle", title: "لا توجد تنزيلات", note: "نزّل أي تلاوة من قائمة خياراتها، وستعمل هنا دون إنترنت.").listRowBackground(Color.clear).listRowSeparator(.hidden)
            } else {
                Text(downloads.progress.isEmpty ? "المساحة المستخدمة: \(downloads.size.arabicDigits)" : "جاري تنزيل \(downloads.progress.count.ar)").font(.body(14, .subheadline)).foregroundStyle(Color.faded).padding(.vertical, 8).plainRow()
            }
            ForEach(downloads.tracks) { track in TrackRow(track: track, queue: downloads.tracks) { EmptyView() }.plainRow() }
                .onDelete { offsets in offsets.map { downloads.tracks[$0].id }.forEach(downloads.remove) }
        }
        .plainList()
        .navigationTitle("تنزيلاتي")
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
                        DatePicker("وقت \(item.title)", selection: time(item), displayedComponents: .hourAndMinute).labelsHidden()
                        Toggle(item.title, isOn: Binding(get: { item.isOn }, set: { on in Task { await reminders.setOn(item.id, on) } })).labelsHidden().tint(.emerald)
                    }
                    .padding(.vertical, 6)
                }
            } footer: { Text("يصلك التذكير في وقته حتى دون إنترنت.").font(.body(14, .footnote)).foregroundStyle(Color.faded) }
            .listRowBackground(Color.card)
        }
        .scrollContentBackground(.hidden)
        .background(Color.paper)
        .navigationTitle("التذكيرات")
        .navigationBarTitleDisplayMode(.inline)
        .alert("الإشعارات متوقفة", isPresented: $reminders.denied) {
            Button("فتح الإعدادات") { if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) } }
            Button("إلغاء", role: .cancel) {}
        } message: { Text("اسمح للتطبيق بالإشعارات من الإعدادات ليصلك التذكير.") }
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
    private let links = [("إكس", "https://x.com/ahmad_alnufais"), ("يوتيوب", "https://youtube.com/@ahmad_alnufais"), ("إنستغرام", "https://www.instagram.com/ahmad_alnufais"), ("تيليغرام", "https://t.me/ahmad_alnufais")]

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("الشيخ أحمد النفيس").font(.title(24, .title2))
                    Text(verbatim: "Sheikh Ahmad Alnufais").font(.body()).foregroundStyle(Color.faded)
                    Text("الشيخ أحمد عبدالعزيز النفيس إمام مسجد الدولة الكبير، دولة الكويت وإمام جامع المزيني منطقة أبو فطيرة.").font(.body()).lineSpacing(6).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 8)
            }
            .listRowBackground(Color.card)
            Section { ForEach(links, id: \.1) { row($0.0, $0.1) } } header: { header("حسابات الشيخ") }.listRowBackground(Color.card)
            Section {
                row("تواصل معنا", "https://www.instagram.com/alnufais_qrn/")
                row("الموقع", "https://alnufaisqrn.com")
                row("سياسة الخصوصية", "https://alnufaisqrn.com/privacy.html")
            } header: { header("التطبيق") }
            .listRowBackground(Color.card)
        }
        .foregroundStyle(Color.ink)
        .scrollContentBackground(.hidden)
        .background(Color.paper)
        .navigationTitle("عن الشيخ والتطبيق")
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
