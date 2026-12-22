import SwiftUI

struct RecitationsView: View {
    @ObservedObject private var store = ContentStore.shared
    @ObservedObject private var router = Router.shared
    @State private var query = ""

    var body: some View {
        NavigationStack(path: $router.recitationsPath) {
            Group { if query.isEmpty { shelves } else { results } }
                .background(Color.paper)
                .navigationTitle("التلاوات")
                .searchable(text: $query, prompt: "ابحث في كل المقاطع")
                .navigationDestination(for: Shelf.self) { ShelfView(shelf: $0) }
                .miniPlayer()
        }
    }

    private var shelves: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], spacing: 12) {
                ForEach(store.catalog.sections) { shelf in
                    NavigationLink(value: shelf) { ShelfTile(shelf: shelf) }.buttonStyle(.plain)
                }
            }
            .padding(20)
            if store.catalog.sections.isEmpty { EmptyNote(icon: "waveform", title: "لا توجد مقاطع بعد", note: "ستظهر التلاوات هنا فور إضافتها.") }
        }
    }

    private var results: some View {
        let found = store.allTracks.filter { ($0.title + " " + $0.tag).matches(query) }
        return List {
            ForEach(found) { track in TrackRow(track: track, queue: found) { EmptyView() }.plainRow() }
            if found.isEmpty { EmptyNote(icon: "magnifyingglass", title: "لا نتائج", note: "جرّب كلمة أخرى، مثل اسم سورة أو رواية.").listRowBackground(Color.clear).listRowSeparator(.hidden) }
        }
        .plainList()
    }
}

struct ShelfView: View {
    let shelf: Shelf
    @ObservedObject private var store = ContentStore.shared
    @State private var selected: String?

    private var group: ItemGroup? { shelf.groups.first { $0.id == selected } ?? shelf.groups.first }

    var body: some View {
        let tracks = (group?.items ?? []).compactMap(store.track)
        List {
            if shelf.groups.count > 1 { chips.listRowBackground(Color.clear).listRowSeparator(.hidden).listRowInsets(EdgeInsets()) }
            ForEach(tracks) { track in TrackRow(track: track, queue: tracks) { EmptyView() }.plainRow() }
        }
        .plainList()
        .navigationTitle(shelf.title)
        .navigationBarTitleDisplayMode(.inline)
        .miniPlayer()
    }

    private var chips: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(shelf.groups) { item in
                    let on = item.id == group?.id
                    Button(item.title) { selected = item.id }
                        .buttonStyle(.plain)
                        .font(.medium(14, .subheadline))
                        .foregroundStyle(on ? Color.onGold : .ink)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 44)
                        .background(on ? Color.gold : .card, in: Capsule())
                        .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 8)
        }
    }
}
