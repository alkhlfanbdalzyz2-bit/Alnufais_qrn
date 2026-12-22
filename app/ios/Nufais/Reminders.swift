import Foundation
import UserNotifications

struct Reminder: Codable, Identifiable {
    let id: String
    let title: String
    let body: String
    var weekday: Int?
    var hour: Int
    var minute: Int
    var isOn = false

    static let defaults = [
        Reminder(id: "sabah", title: "أذكار الصباح", body: "حان وقت أذكار الصباح", hour: 6, minute: 0),
        Reminder(id: "masa", title: "أذكار المساء", body: "حان وقت أذكار المساء", hour: 17, minute: 0),
        Reminder(id: "nawm", title: "أذكار النوم", body: "لا تنسَ أذكار النوم", hour: 22, minute: 30),
        Reminder(id: "kahf", title: "سورة الكهف يوم الجمعة", body: "اليوم يوم الجمعة، لا تنسَ سورة الكهف", weekday: 6, hour: 9, minute: 0)
    ]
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
        let item = list[i], center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: [id])
        guard item.isOn else { return }
        let content = UNMutableNotificationContent()
        content.title = item.title
        content.body = item.body
        content.sound = .default
        var when = DateComponents(hour: item.hour, minute: item.minute)
        when.weekday = item.weekday
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: UNCalendarNotificationTrigger(dateMatching: when, repeats: true)))
    }
}
