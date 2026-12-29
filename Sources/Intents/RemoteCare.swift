import AppIntents
import WidgetKit

/// Care that arrives from outside the app's own screens: the widget's
/// buttons, the reminders and Siri. It works on the saved game, and the app picks the
/// change up as soon as it looks.
@MainActor
enum RemoteCare {

    nonisolated static let didChange = Notification.Name("iVidigotchy.remoteCare")

    @discardableResult
    static func perform(_ care: QuickCare, store: SharedStore = SharedStore(), clock: Clock = SystemClock()) -> CareResult? {
        guard var save = store.loadSave(), save.pet.stage != .egg, save.pet.isAlive else { return nil }
        let preferences = store.loadPreferences()
        let result = save.performRemotely(care, speed: preferences.speed, clock: clock)
        store.saveRemoteCare(save)
        return result
    }

    /// Care named by a widget button or a reminder. Unknown names do nothing.
    static func answer(_ name: String, store: SharedStore = SharedStore(), clock: Clock = SystemClock()) {
        guard let care = QuickCare(rawValue: name), perform(care, store: store, clock: clock) != nil else { return }
        announce(store: store)
    }

    /// Brings everyone else up to date after a change.
    static func announce(store: SharedStore = SharedStore()) {
        if let save = store.loadSave() {
            let preferences = store.loadPreferences()
            let scheduler = NotificationScheduler()
            scheduler.localize = { Strings.t($0, preferences.language) }
            scheduler.retroSound = preferences.retroReminderSound
            if preferences.notificationsEnabled {
                scheduler.reschedule(for: save.pet, speed: preferences.speed, now: Date())
            }
        }
        NotificationCenter.default.post(name: didChange, object: nil)
        WidgetCenter.shared.reloadAllTimelines()
    }
}

/// The widget's buttons.
struct QuickCareIntent: AppIntent {
    static let title: LocalizedStringResource = "Care for your pet"
    static let isDiscoverable = false

    @Parameter(title: "Care") var care: String

    init() {}
    init(_ care: QuickCare) { self.care = care.rawValue }

    @MainActor
    func perform() async throws -> some IntentResult {
        RemoteCare.answer(care)
        return .result()
    }
}
