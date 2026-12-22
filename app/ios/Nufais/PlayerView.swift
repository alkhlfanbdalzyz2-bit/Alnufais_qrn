import AVKit
import SwiftUI

struct PlayButton: View {
    let size: CGFloat
    @ObservedObject private var player = Player.shared
    var body: some View {
        Button(action: player.toggle) {
            ZStack {
                Circle().fill(Color.gold)
                if player.isLoading { ProgressView().tint(.onGold) }
                else { Image(systemName: player.isPlaying ? "pause.fill" : "play.fill").font(.system(size: size * 0.4)).foregroundStyle(Color.onGold) }
            }
            .frame(width: size, height: size)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(player.isPlaying ? "إيقاف مؤقت" : "تشغيل")
    }
}

struct MiniPlayer: View {
    @ObservedObject private var player = Player.shared
    @ObservedObject private var router = Router.shared

    var body: some View {
        if let track = player.current {
            HStack(spacing: 8) {
                Button { router.showPlayer = true } label: {
                    VStack(alignment: .leading, spacing: 0) {
                        Text(track.title).font(.bold(15, .subheadline)).foregroundStyle(Color.ink).lineLimit(1)
                        Text(player.isLoading ? "جاري التحميل…" : track.tag).font(.body(13, .footnote)).foregroundStyle(Color.faded).lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("يفتح المشغّل")
                PlayButton(size: 40)
                Button(action: player.stop) { Image(systemName: "xmark").foregroundStyle(Color.faded).frame(width: 40, height: 44) }.accessibilityLabel("إغلاق المشغّل")
            }
            .padding(.leading, 16).padding(.trailing, 4).padding(.vertical, 6)
            .background(Color.card, in: RoundedRectangle(cornerRadius: 16))
            .overlay(RoundedRectangle(cornerRadius: 16).stroke(Color.line))
            .padding(.horizontal, 12).padding(.bottom, 8)
        }
    }
}

extension View {
    func miniPlayer() -> some View { safeAreaInset(edge: .bottom, spacing: 0) { MiniPlayer() } }
}

struct PlayerView: View {
    @ObservedObject private var player = Player.shared
    @ObservedObject private var library = Library.shared
    @ObservedObject private var downloads = Downloads.shared
    @Environment(\.dismiss) private var dismiss
    @State private var showQueue = false

    var body: some View {
        ZStack {
            LinearGradient(colors: [Color(red: 0.09, green: 0.29, blue: 0.22), Color(red: 0.04, green: 0.055, blue: 0.047)], startPoint: .top, endPoint: .bottom).ignoresSafeArea()
            if let track = player.current { content(track) }
        }
        .environment(\.colorScheme, .dark)
        .presentationDragIndicator(.visible)
        .onChange(of: player.current == nil) { if $0 { dismiss() } }
        .sheet(isPresented: $showQueue) { QueueView().environment(\.layoutDirection, .rightToLeft).presentationDetents([.medium, .large]) }
    }

    private func content(_ track: Track) -> some View {
        VStack(spacing: 20) {
            HStack {
                Button { dismiss() } label: { Image(systemName: "chevron.down").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44) }.accessibilityLabel("إغلاق")
                Spacer()
                Menu { TrackMenu(track: track) } label: { Image(systemName: "ellipsis").font(.system(size: 18, weight: .semibold)).frame(width: 44, height: 44) }.accessibilityLabel("خيارات")
            }
            .foregroundStyle(Color.ivory)
            Spacer(minLength: 0)
            ZStack(alignment: .bottom) {
                EightStar().fill(Color.pine)
                Image("Sheikh").resizable().scaledToFit().clipShape(EightStar())
                EightStar().stroke(Color.gold, lineWidth: 1.5)
            }
            .aspectRatio(1, contentMode: .fit)
            .frame(maxWidth: 320)
            .accessibilityHidden(true)
            Spacer(minLength: 0)
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(track.title).font(.title(22, .title2)).foregroundStyle(Color.ivory).lineLimit(3).minimumScaleFactor(0.8)
                    Text(track.tag).font(.body()).foregroundStyle(Color.ivory.opacity(0.7))
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Button { library.toggleFavourite(track) } label: {
                    Image(systemName: library.isFavourite(track.id) ? "star.fill" : "star").font(.system(size: 22)).foregroundStyle(Color.gold).frame(width: 44, height: 44)
                }
                .accessibilityLabel(library.isFavourite(track.id) ? "إزالة من المفضلة" : "إضافة إلى المفضلة")
            }
            Scrubber(clock: player.clock)
            controls
            extras(track)
        }
        .padding(.horizontal, 24).padding(.top, 12).padding(.bottom, 16)
    }

    /// أزرار التشغيل لا تنعكس مع العربية.
    private var controls: some View {
        HStack(spacing: 0) {
            button("backward.end.fill", "السابق", action: player.previous)
            button("gobackward.15", "ترجيع ١٥ ثانية") { player.skip(-15) }
            PlayButton(size: 72).padding(.horizontal, 8)
            button("goforward.15", "تقديم ١٥ ثانية") { player.skip(15) }
            button("forward.end.fill", "التالي", action: player.next).disabled(!player.hasNext).opacity(player.hasNext ? 1 : 0.35)
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    private func button(_ icon: String, _ label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Image(systemName: icon).font(.system(size: 24)).foregroundStyle(Color.ivory).frame(maxWidth: .infinity, minHeight: 56).contentShape(Rectangle()) }.accessibilityLabel(label)
    }

    private func extras(_ track: Track) -> some View {
        HStack(spacing: 0) {
            Menu {
                Picker("السرعة", selection: Binding(get: { player.rate }, set: player.setRate)) {
                    ForEach(Player.rates, id: \.self) { Text($0.label).tag($0) }
                }
            } label: { Text(player.rate.label).font(.bold()).frame(maxWidth: .infinity, minHeight: 44) }
            .accessibilityLabel("سرعة التلاوة")
            Menu {
                Picker("مؤقت النوم", selection: Binding(get: { player.sleep }, set: player.setSleep)) {
                    Text("بدون مؤقت").tag(SleepTimer.off)
                    Text("نهاية المقطع").tag(SleepTimer.endOfTrack)
                    ForEach([15, 30, 45, 60], id: \.self) { Text("بعد \($0.ar) دقيقة").tag(SleepTimer.minutes($0)) }
                }
            } label: { Image(systemName: player.sleep == .off ? "moon" : "moon.fill").font(.system(size: 20)).frame(maxWidth: .infinity, minHeight: 44) }
            .accessibilityLabel(player.sleep == .off ? "مؤقت النوم" : "مؤقت النوم مفعّل")
            downloadButton(track)
            ZStack {
                Image(systemName: "airplayaudio").font(.system(size: 20)).accessibilityHidden(true)
                RoutePicker().accessibilityLabel("اختيار السماعة")
            }
            .frame(maxWidth: .infinity).frame(height: 44)
            Button { showQueue = true } label: { Image(systemName: "list.bullet").font(.system(size: 20)).frame(maxWidth: .infinity, minHeight: 44) }.accessibilityLabel("قائمة التشغيل")
        }
        .foregroundStyle(Color.ivory)
    }

    @ViewBuilder private func downloadButton(_ track: Track) -> some View {
        if let value = downloads.progress[track.id] {
            Button { downloads.cancel(track.id) } label: {
                ZStack {
                    Circle().stroke(Color.ivory.opacity(0.25), lineWidth: 2.5)
                    Circle().trim(from: 0, to: max(0.03, value)).stroke(Color.gold, lineWidth: 2.5).rotationEffect(.degrees(-90))
                }
                .frame(width: 22, height: 22).frame(maxWidth: .infinity, minHeight: 44)
            }
            .accessibilityLabel("إلغاء التنزيل")
        } else {
            let saved = downloads.isSaved(track.id)
            Button { downloads.start(track) } label: { Image(systemName: saved ? "arrow.down.circle.fill" : "arrow.down.circle").font(.system(size: 20)).frame(maxWidth: .infinity, minHeight: 44) }
                .disabled(saved)
                .accessibilityLabel(saved ? "محمّلة" : "تنزيل")
        }
    }
}

extension Float {
    var label: String { (self == 1 ? "1" : self == 0.75 ? "0.75" : String(self)).arabicDigits.replacingOccurrences(of: ".", with: "٫") + "×" }
}

struct Scrubber: View {
    @ObservedObject var clock: PlayerClock
    @State private var dragging: Double?

    var body: some View {
        let shown = dragging ?? clock.position, total = max(clock.duration, 1)
        VStack(spacing: 0) {
            Slider(value: Binding(get: { min(shown, total) }, set: { dragging = $0 }), in: 0...total) { editing in
                if editing { dragging = clock.position } else if let value = dragging { Player.shared.seek(to: value); dragging = nil }
            }
            .tint(.gold)
            .disabled(clock.duration == 0)
            .accessibilityLabel("موضع التلاوة")
            .accessibilityValue(Nufais.clock(shown))
            HStack {
                Text(Nufais.clock(shown))
                Spacer()
                Text(clock.duration > 0 ? Nufais.clock(clock.duration) : "--")
            }
            .font(.body(13, .footnote)).monospacedDigit().foregroundStyle(Color.ivory.opacity(0.7))
        }
        .environment(\.layoutDirection, .leftToRight)
    }
}

struct RoutePicker: UIViewRepresentable {
    func makeUIView(context: Context) -> AVRoutePickerView {
        let view = AVRoutePickerView()
        view.tintColor = .clear // الأيقونة من التطبيق ليطابق حجمها بقية الأزرار، وهذا الزر الشفاف فوقها يفتح القائمة
        view.activeTintColor = .clear
        return view
    }
    func updateUIView(_ view: AVRoutePickerView, context: Context) {}
}

struct QueueView: View {
    @ObservedObject private var player = Player.shared
    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
                List(Array(player.queue.enumerated()), id: \.offset) { i, track in
                    Button { player.jump(to: i) } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(track.title).font(.medium()).foregroundStyle(i == player.index ? Color.goldText : .ink)
                                Text(track.tag).font(.body(14, .subheadline)).foregroundStyle(Color.faded)
                            }
                            Spacer()
                            if i == player.index { Image(systemName: "speaker.wave.2.fill").foregroundStyle(Color.goldText) }
                        }
                        .padding(.vertical, 8)
                    }
                    .plainRow()
                    .id(i)
                }
                .plainList()
                .onAppear { proxy.scrollTo(player.index, anchor: .center) }
            }
            .navigationTitle("قائمة التشغيل")
            .navigationBarTitleDisplayMode(.inline)
        }
    }
}
