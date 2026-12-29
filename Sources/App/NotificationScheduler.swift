@preconcurrency import UserNotifications

/// Books local notifications for the moments the forecast predicts. Text
/// comes through `localize`, so it follows the language chosen in the app
/// rather than the system one.
@MainActor
final class NotificationScheduler {

    var localize: (String) -> String = { $0 }
    /// The app's own chirp, or the sound the person chose for the system.
    var retroSound = true
    nonisolated static let soundFile = "Reminder.wav"
    private let center = UNUserNotificationCenter.current()
    private static let prefix = "ividigotchy.need."

    /// Lets each reminder be answered with a button, without opening the app.
    func registerActions() {
        center.setNotificationCategories(Set(Forecast.Alert.allCases.filter { !$0.care.isEmpty }.map { alert in
            let actions = alert.care.map { care in
                UNNotificationAction(identifier: care.rawValue, title: localize("quick.\(care.rawValue)"),
                                     icon: UNNotificationActionIcon(systemImageName: care.symbol))
            }
            return UNNotificationCategory(identifier: Self.prefix + alert.rawValue, actions: actions, intentIdentifiers: [])
        }))
    }

    func requestAuthorization() {
        center.requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    func authorizationDenied() async -> Bool {
        await center.notificationSettings().authorizationStatus == .denied
    }

    /// Far enough ahead that a pet left alone for days can still call for help.
    static let horizon: TimeInterval = 4 * 24 * 3600

    func reschedule(for pet: PetState, speed: Double, now: Date) {
        var items = Forecast.upcoming(for: pet, speed: speed, from: now, horizon: Self.horizon)
        // Demo days last minutes, so there is no real night to respect.
        if speed == 1 { items = Forecast.respectingTheNight(items, routine: pet.routine) }
        schedule(items, petName: pet.name)
    }

    func schedule(_ items: [Forecast.Item], petName: String) {
        cancelAll()
        let now = Date()
        for item in items where item.date.timeIntervalSince(now) > 60 {
            let content = UNMutableNotificationContent()
            let key = "notif.\(item.alert.rawValue)"
            content.title = String(format: localize(key), petName)
            content.body = String(format: localize("\(key).body"), petName)
            content.sound = retroSound ? UNNotificationSound(named: UNNotificationSoundName(Self.soundFile)) : .default
            content.categoryIdentifier = Self.prefix + item.alert.rawValue
            let trigger = UNTimeIntervalNotificationTrigger(timeInterval: item.date.timeIntervalSince(now), repeats: false)
            center.add(UNNotificationRequest(identifier: Self.prefix + item.alert.rawValue,
                                             content: content, trigger: trigger))
        }
    }

    func cancelAll() {
        center.removePendingNotificationRequests(withIdentifiers: Forecast.Alert.allCases.map { Self.prefix + $0.rawValue })
    }

    func clearDelivered() {
        center.removeAllDeliveredNotifications()
    }
}

extension Forecast.Alert {
    /// The care that answers each reminder.
    var care: [QuickCare] {
        switch self {
        case .critical: return [.medicine, .feed]
        case .sick: return [.medicine]
        case .hungry: return [.feed]
        case .tantrum: return [.teach]
        case .dirty: return [.clean]
        case .sleepy: return [.lights]
        case .bored, .grown: return []
        }
    }
}
