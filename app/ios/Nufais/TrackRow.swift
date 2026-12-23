import SwiftUI

/// سطر تلاوة: الضغط يشغّل، والقائمة للمفضلة والتنزيل والمشاركة.
struct TrackRow<Leading: View>: View {
    let track: Track
    let queue: [Track]
    var title: String?
    var detail: String?
    @ViewBuilder var leading: () -> Leading
    @ObservedObject private var player = Player.shared
    @ObservedObject private var downloads = Downloads.shared
    @ObservedObject private var library = Library.shared

    private var isCurrent: Bool { player.current?.id == track.id }

    var body: some View {
        HStack(spacing: 12) {
            Button { player.play(queue, at: track.id) } label: {
                HStack(spacing: 12) {
                    leading()
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title ?? track.title.tr).font(.medium()).foregroundStyle(isCurrent ? Color.goldText : .ink)
                            .fixedSize(horizontal: false, vertical: true)
                        HStack(spacing: 6) {
                            if downloads.isSaved(track.id) {
                                Image(systemName: "arrow.down.circle.fill").font(.system(size: 13)).foregroundStyle(Color.emerald).accessibilityLabel(L("محمّلة", "Downloaded"))
                            }
                            Text(downloads.progress[track.id].map { L("جاري التنزيل \(Int($0 * 100).ar)٪", "Downloading \(Int($0 * 100).ar)%") } ?? detail ?? track.tag.tr)
                                .font(.body(14, .subheadline)).foregroundStyle(Color.faded)
                        }
                    }
                    Spacer(minLength: 0)
                    if isCurrent {
                        Image(systemName: player.isPlaying ? "speaker.wave.2.fill" : "pause.fill").foregroundStyle(Color.goldText).accessibilityLabel(player.isPlaying ? L("تعمل الآن", "Playing") : L("متوقفة", "Paused"))
                    }
                }
                .multilineTextAlignment(.leading)
                .padding(.vertical, 12)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            Menu { TrackMenu(track: track) } label: {
                Image(systemName: "ellipsis").foregroundStyle(Color.faded).frame(width: 44, height: 44).contentShape(Rectangle())
            }
            .accessibilityLabel(L("خيارات \(title ?? track.title)", "Options for \(title ?? track.title.tr)"))
        }
    }
}

struct TrackMenu: View {
    let track: Track
    @ObservedObject private var downloads = Downloads.shared
    @ObservedObject private var library = Library.shared

    var body: some View {
        Button { library.toggleFavourite(track) } label: {
            library.isFavourite(track.id) ? Label(L("إزالة من المفضلة", "Remove from favourites"), systemImage: "star.slash") : Label(L("إضافة إلى المفضلة", "Add to favourites"), systemImage: "star")
        }
        if downloads.isSaved(track.id) {
            Button(role: .destructive) { downloads.remove(track.id) } label: { Label(L("حذف التنزيل", "Delete download"), systemImage: "trash") }
        } else if downloads.progress[track.id] != nil {
            Button { downloads.cancel(track.id) } label: { Label(L("إلغاء التنزيل", "Cancel download"), systemImage: "xmark") }
        } else {
            Button { downloads.start(track) } label: { Label(L("تنزيل", "Download"), systemImage: "arrow.down.circle") }
        }
        Button { library.toggleListened(track.id) } label: {
            library.listened.contains(track.id) ? Label(L("لم أستمع إليها", "Mark as not heard"), systemImage: "circle") : Label(L("استمعت إليها", "Mark as heard"), systemImage: "checkmark.circle")
        }
        ShareLink(item: URL(string: "https://alnufaisqrn.com")!, message: Text(L("\(track.title) — الشيخ أحمد النفيس", "\(track.title.tr) — Sheikh Ahmad Alnufais"))) { Label(L("مشاركة", "Share"), systemImage: "square.and.arrow.up") }
    }
}

/// رقم داخل النجمة الثمانية، كعلامة الآية في المصحف.
struct StarNumber: View {
    let number: Int
    var done = false
    var body: some View {
        ZStack {
            EightStar().fill(done ? Color.emerald : .clear)
            EightStar().stroke(done ? Color.emerald : .gold, lineWidth: 1.2)
            Text(number.ar).font(.custom("IBMPlexSansArabic-Medium", fixedSize: 14)).foregroundStyle(done ? Color.ivory : .goldText)
        }
        .frame(width: 44, height: 44)
        .accessibilityHidden(true)
    }
}
