import Observation
import SwiftData
import SwiftUI
import WidgetKit

/// A short-lived expression layered over the pet's mood: chewing, laughing…
struct Reaction: Equatable {
    let face: PetPose.Face
    let until: Date
}

struct Toast: Identifiable, Equatable {
    let id = UUID()
    let text: String
    let symbol: String
    var isWarning = false
}

struct AwaySummary: Identifiable {
    let id = UUID()
    let duration: TimeInterval
    let before: Needs
    let after: Needs
    let lines: [String]
}

/// The single source of truth for the running app: the saved game, the
/// preferences, the transient UI moments and the audio-visual feedback.
@MainActor
@Observable
final class AppModel {

    // MARK: State

    private(set) var save: GameSave
    var preferences: Preferences {
        didSet { preferencesChanged(from: oldValue) }
    }

    var reaction: Reaction?
    /// True while the pet is splashing in the tub after a bath.
    var bathing = false
    @ObservationIgnored var bathRound = 0
    var toast: Toast?
    var awaySummary: AwaySummary?
    /// Set by a test launch to try the games by ear without VoiceOver.
    var forcesAudioCues = false
    /// The games that are normally read by eye speak in beeps instead.
    var playsByEar: Bool { forcesAudioCues || UIAccessibility.isVoiceOverRunning }
    var evolvedTo: LifeStage?
    /// How many themed layers are stacked (root, sheets, covers); the top
    /// one hosts the toasts.
    var presentationDepth = 0
    /// Where the pet stands inside the effects layer, for particles.
    var petAnchor = CGPoint(x: 200, y: 260)

    @ObservationIgnored let audio = AudioEngine()
    @ObservationIgnored let haptics = Haptics()
    @ObservationIgnored let effects = EffectsScene()
    @ObservationIgnored let notifications = NotificationScheduler()
    @ObservationIgnored let cloud = CloudSync()
    @ObservationIgnored private let store: SharedStore
    @ObservationIgnored let clock: Clock
    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var timer: Timer?
    @ObservationIgnored private var ticksSinceSave = 0
    @ObservationIgnored private var seenRemoteCare = 0
    @ObservationIgnored private var hasBeenActive = false
    @ObservationIgnored private var queuedToasts: [Toast] = []
    @ObservationIgnored private var careObserver: NSObjectProtocol?
    /// Identifies the only round allowed to award a result.
    var activeGameID: UUID?
    /// Whether the last finished round beat the player's best.
    var newRecord = false

    var pet: PetState { save.pet }
    var household: Household { save.household }
    var stats: LifetimeStats { save.stats }
    var language: AppLanguage { preferences.language }
    /// Today's goals as they stand now, even just after midnight.
    var today: DailyProgress { save.daily.on(clock.now) }

    /// Which tab a tabbed sheet opens on; only screenshots change it.
    static var qaInitialTab: Int {
        #if DEBUG
        UserDefaults.standard.integer(forKey: "qaTab")
        #else
        0
        #endif
    }

    init(store: SharedStore = SharedStore(), clock: Clock = SystemClock()) {
        self.store = store
        self.clock = clock
        self.preferences = store.loadPreferences()
        self.seenRemoteCare = store.remoteCareCount
        self.save = store.loadSave() ?? GameSave(now: clock.now)
        applyFeedbackPreferences()
        notifications.localize = { [weak self] key in self?.t(key) ?? key }
        notifications.registerActions()
        cloud.onRemoteChange = { [weak self] remote in self?.adopt(remote) }
        // Siri runs inside the app, sometimes while it is on screen.
        careObserver = NotificationCenter.default.addObserver(
            forName: RemoteCare.didChange, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.takeRemoteCare() }
            }
        #if DEBUG
        applyQAArguments()
        #endif
    }

    func attach(_ context: ModelContext) {
        guard self.context == nil else { return }
        self.context = context
        shareFamily()
        #if DEBUG
        seedQAJournal(into: context)
        #endif
    }

    // MARK: Translation

    func t(_ key: String) -> String { Strings.t(key, language) }

    func t(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: t(key), arguments: arguments)
    }

    var colorScheme: ColorScheme? {
        switch preferences.theme {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    // MARK: Lifecycle

    func sceneBecameActive() {
        audio.start()
        haptics.start()
        hasBeenActive = true
        // iCloud first: if another device is ahead, what the widget did to
        // this stale copy never happened.
        reloadRemoteCare()
        if preferences.iCloudSync {
            cloud.start()
            if let remote = cloud.pull() { adopt(remote) }
        }
        // A tap on the widget brings the pet up to date without the player
        // seeing any of it, so the absence counts from when the app closed.
        let left = store.takeAwayMark().flatMap { $0.petID == pet.id ? $0 : nil }
        let unseen = save.pending.filter { $0.petID == pet.id }.map(\.event)
        playPendingEvents()
        let away = clock.now.timeIntervalSince(left?.date ?? save.pet.lastUpdate)
        catchUp(showSummary: away > 10 * 60, since: left, unseen: unseen)
        startTimer()
        notifications.cancelAll()
        notifications.clearDelivered()
    }

    func sceneWentToBackground() {
        // Siri can launch the app straight into the background. Nothing was
        // played, so nothing may be pushed over the other devices.
        guard hasBeenActive else { return }
        settle()
        save.syncedRevision = nil
        timer?.invalidate()
        timer = nil
        persist()
        if pet.stage != .egg {
            store.saveAwayMark(AwayMark(petID: pet.id, date: clock.now, needs: pet.needs))
        }
        if preferences.iCloudSync { cloud.push(save) }
        audio.stop()
        haptics.stop()
        rescheduleNotifications()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func startTimer() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    // MARK: Simulation

    func makeEngine() -> PetEngine {
        PetEngine(state: save.pet, speed: preferences.speed, clock: clock)
    }

    /// Brings the pet up to now and plays whatever happened on the way, so
    /// an action never swallows an evolution or a farewell.
    func settle(speed: Double? = nil) {
        takeRemoteCare()
        let events = save.settle(speed: speed ?? preferences.speed, clock: clock)
        guard !events.isEmpty else { return }
        // Written at once, so the widget never replays the same event.
        persist()
        handle(events, live: true)
    }

    /// Picks up care given from the widget or Siri since the last look.
    func takeRemoteCare() {
        reloadRemoteCare()
        playPendingEvents()
    }

    private func reloadRemoteCare() {
        let count = store.remoteCareCount
        guard count != seenRemoteCare else { return }
        seenRemoteCare = count
        if let stored = store.loadSave() { save = stored }
    }

    /// Tells the story of what happened outside the app. It waits for the
    /// journal to be ready, so no line is dropped in a background launch.
    private func playPendingEvents() {
        guard context != nil, !save.pending.isEmpty else { return }
        let pending = save.pending.filter { $0.petID == pet.id }
        save.pending = []
        persist()
        for item in pending {
            handle([item.event], live: false, at: item.date)
            if case .evolved(let stage) = item.event, pet.isAlive { evolvedTo = stage }
        }
        checkAchievements()
    }

    func tick() {
        settle()
        ticksSinceSave += 1
        if ticksSinceSave >= 10 {
            ticksSinceSave = 0
            persist()
            checkAchievements()
        }
    }

    /// Runs the missed time in one go and, after a real absence, prepares
    /// the "while you were away" card.
    private func catchUp(showSummary: Bool, since left: AwayMark? = nil, unseen: [PetEvent] = []) {
        let before = save.pet
        var events = save.settle(speed: preferences.speed, clock: clock)
        handle(events, live: false)
        persist()
        // A growth spurt while away still gets its reveal.
        if pet.isAlive, let grown = events.compactMap({ event -> LifeStage? in
            if case .evolved(let stage) = event { return stage }
            return nil
        }).last {
            evolvedTo = grown
        }
        // A farewell tells its own story; no summary on top of it.
        guard showSummary, before.stage != .egg, before.isAlive, pet.isAlive else { return }

        // What the widget already lived through belongs in the story too.
        events = unseen + events
        var lines: [String] = []
        let poops = events.filter { $0 == .pooped }.count
        if poops > 0 { lines.append(poops == 1 ? t("event.pooped.one") : t("event.pooped", poops)) }
        let tantrums = events.filter { $0 == .tantrumStarted }.count
        if tantrums > 0 { lines.append(tantrums == 1 ? t("event.tantrums.one") : t("event.tantrums", tantrums)) }
        if events.contains(.fellAsleep) { lines.append(t("event.slept")) }
        if events.contains(.gotSick) { lines.append(t("event.gotSick", pet.name)) }
        for case .evolved(let stage) in events {
            lines.append(t("event.evolved", pet.name, t("stage.\(stage.rawValue)")))
        }
        awaySummary = AwaySummary(duration: clock.now.timeIntervalSince(left?.date ?? before.lastUpdate),
                                  before: left?.needs ?? before.needs, after: pet.needs, lines: lines)
    }

    private func handle(_ events: [PetEvent], live: Bool, at date: Date? = nil) {
        for event in events {
            if event.isMemorable { record(event, at: date) }
            if case .farewell = event { clearMoments() }
            guard live else {
                if case .farewell = event { archivePet() }
                continue
            }
            switch event {
            case .evolved(let stage):
                guard pet.isAlive else { continue }
                evolvedTo = stage
                effects.play(.evolution, at: petAnchor)
                audio.play(.evolve)
                haptics.play(.evolve)
                WidgetCenter.shared.reloadAllTimelines()
            case .pooped:
                audio.play(.bubble)
                say(t("a11y.pooped", pet.name))
            case .fellAsleep:
                say(t("a11y.fellAsleep", pet.name))
            case .wokeUp:
                audio.play(.chirp)
                say(t("a11y.wokeUp", pet.name))
            case .gotSick:
                audio.play(.sad)
                haptics.play(.warning)
                say(t("event.gotSick", pet.name))
            case .tantrumStarted:
                show(Toast(text: t("toast.tantrum", pet.name), symbol: "exclamationmark.bubble.fill", isWarning: true))
                audio.play(.refuse)
            case .lightsMistake:
                show(Toast(text: t("toast.lightsMistake"), symbol: "lightbulb.fill", isWarning: true))
            case .farewell:
                archivePet()
                audio.play(.farewell)
            default:
                break
            }
        }
    }

    // MARK: Memories

    func record(_ event: PetEvent, at date: Date? = nil) {
        let name = pet.name
        let entry: (String, [String], String)?
        switch event {
        case .hatched: entry = ("event.hatched", [name], "sparkles")
        case .evolved(let stage):
            if stage == .adult, let form = pet.form {
                entry = ("event.becameForm", [name, "form.\(form.rawValue)"], form.isRare ? "star.circle.fill" : "arrow.up.circle.fill")
            } else {
                entry = ("event.evolved", [name, "stage.\(stage.rawValue)"], "arrow.up.circle.fill")
            }
        case .gotSick: entry = ("event.gotSick", [name], "thermometer.medium")
        case .recovered: entry = ("event.recovered", [name], "cross.case.fill")
        case .ateTooMuch: entry = ("event.ateTooMuch", [name], "birthday.cake.fill")
        case .farewell: entry = ("event.farewell", [name], "moon.stars.fill")
        default: entry = nil
        }
        guard let entry, let context else { return }
        context.insert(JournalEntry(date: date ?? pet.simClock, petID: pet.id, key: entry.0,
                                    arguments: entry.1, symbol: entry.2))
        try? context.save()
    }

    /// Journal arguments that are themselves keys get translated on display.
    func journalText(_ entry: JournalEntry) -> String {
        let args = entry.arguments.enumerated().map { index, argument in
            // The first argument is always a literal pet name, even if it
            // happens to match a translation key such as "stage.baby".
            index == 1 && (entry.key == "event.evolved" || entry.key == "event.becameForm")
                ? t(argument) : argument
        }
        return String(format: t(entry.key), arguments: args)
    }

    private func archivePet() {
        save.stats.longestLife = max(save.stats.longestLife, pet.age)
        if !save.family.contains(where: { $0.id == pet.id }) {
            let gift = GameSave.legacy(of: pet)
            save.household.coins += gift
            save.stats.coinsEarned += gift
            save.remember([FamilyRecord(pet: pet, endedAt: pet.simClock)])
        }
        shareFamily()
        persist()
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// Keeps the album on this device and the family list that travels
    /// through iCloud telling the same story.
    private func shareFamily() {
        guard let context else { return }
        let album = (try? context.fetch(FetchDescriptor<AlbumEntry>())) ?? []
        save.remember(album.map(FamilyRecord.init))
        let known = Set(album.map(\.petID))
        let missing = save.family.filter { !known.contains($0.id) }
        guard !missing.isEmpty else { return }
        missing.forEach { context.insert(AlbumEntry(record: $0)) }
        try? context.save()
    }

    // MARK: Persistence

    /// Takes over a newer save from another device.
    func adopt(_ remote: GameSave) {
        guard preferences.iCloudSync else { return }
        // Care given from the widget while the app slept is on disk only;
        // writing the copy in memory over it would undo that care.
        reloadRemoteCare()
        guard save.shouldAdopt(remote) else {
            // This pet stays, but the other device's memories are welcome.
            save.mergeMemories(from: remote)
            shareFamily()
            persist()
            return
        }
        clearMoments()
        // What this device last saw is not where this save comes from.
        _ = store.takeAwayMark()
        let local = save
        // Everything was erased on the other device: the album and journal
        // kept here go too, or they would bring the old family back.
        if let erased = remote.resetAt, erased > (local.resetAt ?? .distantPast) { forgetMemories(before: erased) }
        save = remote
        save.pending = []
        save.syncedRevision = nil
        save.mergeMemories(from: local)
        shareFamily()
        persist()
        // A pet that ended on the other device still earns its album page here.
        if !pet.isAlive { archivePet() }
        WidgetCenter.shared.reloadAllTimelines()
    }

    func persist() {
        store.save(save)
    }

    /// Erases the album and the journal, or only what is older than a
    /// reset made elsewhere: a life that ended here after it is kept.
    private func forgetMemories(before limit: Date = .distantFuture) {
        guard let context else { return }
        try? context.delete(model: JournalEntry.self, where: #Predicate { $0.date <= limit })
        try? context.delete(model: AlbumEntry.self, where: #Predicate { $0.endedAt <= limit })
        try? context.save()
    }

    private func preferencesChanged(from old: Preferences) {
        store.save(preferences)
        applyFeedbackPreferences()
        if old.musicEnabled != preferences.musicEnabled { audio.setMusic(enabled: preferences.musicEnabled) }
        if old.demoMode != preferences.demoMode {
            // Settle the time so far at the old speed before switching.
            settle(speed: old.speed)
            persist()
        }
        if !old.iCloudSync, preferences.iCloudSync {
            cloud.start()
            if let remote = cloud.pull() { adopt(remote) }
            cloud.push(save)
        }
        if old.notificationsEnabled != preferences.notificationsEnabled {
            if preferences.notificationsEnabled {
                notifications.requestAuthorization()
            } else {
                notifications.cancelAll()
                notifications.clearDelivered()
            }
        }
        if old.language != preferences.language { notifications.registerActions() }
        if old.language != preferences.language || old.demoMode != preferences.demoMode {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private func applyFeedbackPreferences() {
        audio.isSoundEnabled = preferences.soundEnabled
        audio.isMusicEnabled = preferences.musicEnabled
        haptics.isEnabled = preferences.hapticsEnabled
    }

    func rescheduleNotifications() {
        guard preferences.notificationsEnabled else {
            notifications.cancelAll()
            return
        }
        notifications.retroSound = preferences.retroReminderSound
        notifications.reschedule(for: pet, speed: preferences.speed, now: clock.now)
    }

    // MARK: Toasts and achievements

    /// Shows a message once the ones before it have had their turn.
    func queue(_ toast: Toast) {
        if self.toast == nil { show(toast) } else { queuedToasts.append(toast) }
    }

    /// Says out loud what sighted players get from a sound or a picture.
    func say(_ text: String) {
        AccessibilityNotification.Announcement(text).post()
    }

    func show(_ toast: Toast) {
        withAnimation(.spring(response: 0.4, dampingFraction: 0.8)) { self.toast = toast }
        // It fades in a moment, so VoiceOver has to say it out loud.
        say(toast.text)
        let id = toast.id
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.6) { [weak self] in
            guard self?.toast?.id == id else { return }
            withAnimation(.easeOut(duration: 0.3)) { self?.toast = nil }
            guard let self, !self.queuedToasts.isEmpty else { return }
            self.show(self.queuedToasts.removeFirst())
        }
    }

    func checkAchievements() {
        let fresh = save.refreshAchievements(now: clock.now)
        guard !fresh.isEmpty else { return }
        persist()
        for achievement in fresh {
            queue(Toast(text: t("toast.achievement", t("ach.\(achievement.rawValue)")), symbol: achievement.symbol))
        }
        audio.play(.achievement)
        haptics.play(.success)
    }

    // MARK: Mutations used by the care and shop extensions

    func mutate(_ change: (inout GameSave) -> Void) {
        takeRemoteCare()
        change(&save)
        save.modifiedAt = clock.now
        save.syncedRevision = nil
        persist()
    }

    var now: Date { clock.now }

    func clearMoments() {
        reaction = nil
        bathing = false
        toast = nil
        queuedToasts = []
        awaySummary = nil
        evolvedTo = nil
        activeGameID = nil
    }

    func resetEverything() {
        clearMoments()
        forgetMemories()
        let routine = pet.routine
        save = GameSave(now: clock.now)
        save.pet.routine = routine
        save.resetAt = clock.now
        persist()
        // Overwrite the cloud copy too, or the old pet would come straight back.
        if preferences.iCloudSync { cloud.push(save) }
        notifications.cancelAll()
        WidgetCenter.shared.reloadAllTimelines()
    }
}
