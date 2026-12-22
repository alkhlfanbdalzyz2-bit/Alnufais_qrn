import Foundation
import UIKit

/// المفضلة وما استُمع إليه وعدّاد الأذكار. كلها محفوظة على الجهاز فقط.
@MainActor
final class Library: ObservableObject {
    static let shared = Library()
    private let store = UserDefaults.standard

    @Published private(set) var favourites: [Track] { didSet { save(favourites, "favourites") } }
    @Published private(set) var listened: Set<String> { didSet { save(listened, "listened") } }
    @Published private(set) var counts: [String: Int] { didSet { save(counts, "azkar") } }

    private init() {
        func load<T: Decodable>(_ type: T.Type, _ key: String) -> T? {
            UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(type, from: $0) }
        }
        favourites = load([Track].self, "favourites") ?? []
        listened = load(Set<String>.self, "listened") ?? []
        counts = UserDefaults.standard.string(forKey: "azkarDay") == Self.today ? load([String: Int].self, "azkar") ?? [:] : [:]
    }

    private func save<T: Encodable>(_ value: T, _ key: String) { store.set(try? JSONEncoder().encode(value), forKey: key) }

    private static var today: String {
        let d = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: Date())
        return "\(d.year!)-\(d.month!)-\(d.day!)"
    }

    // MARK: - المفضلة

    func isFavourite(_ id: String) -> Bool { favourites.contains { $0.id == id } }

    func toggleFavourite(_ track: Track) {
        if isFavourite(track.id) { favourites.removeAll { $0.id == track.id } } else { favourites.insert(track, at: 0) }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
    }

    // MARK: - الختمة

    func toggleListened(_ id: String) { if listened.remove(id) == nil { listened.insert(id) } }
    func markListened(_ id: String) { listened.insert(id) }
    func resetListened() { listened = [] }

    // MARK: - الأذكار

    /// تبدأ العدّادات من الصفر كل يوم.
    func startAzkarDay() {
        guard store.string(forKey: "azkarDay") != Self.today else { return }
        store.set(Self.today, forKey: "azkarDay")
        counts = [:]
    }

    func remaining(_ dhikr: Dhikr) -> Int { max(0, dhikr.count - (counts[dhikr.id] ?? 0)) }

    func count(_ dhikr: Dhikr) {
        guard remaining(dhikr) > 0 else { return }
        startAzkarDay()
        counts[dhikr.id, default: 0] += 1
        if remaining(dhikr) == 0 { UINotificationFeedbackGenerator().notificationOccurred(.success) } else { UIImpactFeedbackGenerator(style: .light).impactOccurred() }
    }

    func reset(_ set: AzkarSet) { set.items.forEach { counts[$0.id] = nil } }
    func done(_ set: AzkarSet) -> Int { set.items.filter { remaining($0) == 0 }.count }
}
