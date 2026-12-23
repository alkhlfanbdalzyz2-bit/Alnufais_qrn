import Foundation
import UserNotifications

struct Reminder: Codable, Identifiable {
    let id: String
    var weekday: Int?
    var hour: Int
    var minute: Int
    var isOn = false

    static let defaults = [
        Reminder(id: "sabah", hour: 6, minute: 0),
        Reminder(id: "masa", hour: 17, minute: 0),
        Reminder(id: "nawm", hour: 22, minute: 30),
        Reminder(id: "kahf", weekday: 6, hour: 9, minute: 0)
    ]

    var title: String {
        switch id {
        case "sabah": return L("أذكار الصباح", "Morning adhkar")
        case "masa": return L("أذكار المساء", "Evening adhkar")
        case "nawm": return L("أذكار النوم", "Bedtime adhkar")
        default: return L("سورة الكهف يوم الجمعة", "Al-Kahf on Friday")
        }
    }

    var body: String {
        switch id {
        case "sabah": return L("حان وقت أذكار الصباح", "It is time for the morning adhkar")
        case "masa": return L("حان وقت أذكار المساء", "It is time for the evening adhkar")
        case "nawm": return L("لا تنسَ أذكار النوم", "Remember the bedtime adhkar")
        default: return L("اليوم يوم الجمعة، لا تنسَ سورة الكهف", "Today is Friday. Remember Surah Al-Kahf")
        }
    }
}

@MainActor
final class Reminders: ObservableObject {
    static let shared = Reminders()
    @Published private(set) var list: [Reminder]
    @Published var denied = false

    private init() {
        let saved = UserDefaults.standard.data(forKey: "reminders").flatMap { try? JSONDecoder().decode([Reminder].self, from: $0) } ?? []
        list = Reminder.defaults.map { base in
            guard let old = saved.first(where: { $0.id == base.id }) else { return base }
            var item = base
            (item.hour, item.minute, item.isOn) = (old.hour, old.minute, old.isOn)
            return item
        }
    }

    func setOn(_ id: String, _ on: Bool) async {
        if on {
            let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
            guard granted else { denied = true; return }
        }
        await update(id) { $0.isOn = on }
    }

    func setTime(_ id: String, _ date: Date) async {
        let time = Calendar.current.dateComponents([.hour, .minute], from: date)
        await update(id) { $0.hour = time.hour ?? $0.hour; $0.minute = time.minute ?? $0.minute }
    }

    private func update(_ id: String, _ change: (inout Reminder) -> Void) async {
        guard let i = list.firstIndex(where: { $0.id == id }) else { return }
        change(&list[i])
        UserDefaults.standard.set(try? JSONEncoder().encode(list), forKey: "reminders")
        await schedule(list[i])
    }

    /// التذكيرات المفعّلة تُجدول من جديد لتصل باللغة المختارة.
    func languageChanged() {
        objectWillChange.send()
        let active = list.filter(\.isOn)
        Task { for item in active { await schedule(item) } }
    }

    private func schedule(_ item: Reminder) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [item.id])
        guard item.isOn else { return }
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.body
        content.sound = .default
        var when = DateComponents(hour: item.hour, minute: item.minute)
        when.weekday = item.weekday
        try? await center.add(UNNotificationRequest(identifier: item.id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true)))
    }
}
