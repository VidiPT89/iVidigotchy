import Foundation

enum AppLanguage: String, Codable, CaseIterable, Identifiable {
    case pt, en
    var id: String { rawValue }
    var label: String { self == .pt ? "PT" : "EN" }
    var flag: String { self == .pt ? "🇵🇹" : "🇬🇧" }
    var nativeName: String { self == .pt ? "Português" : "English" }
    /// The best match for the device, used until the player picks one.
    static func matching(_ preferred: [String] = Locale.preferredLanguages) -> AppLanguage {
        preferred.first.map { $0.lowercased().hasPrefix("pt") } ?? false ? .pt : .en
    }
    /// Dates and numbers follow the language picked in the app, not the system.
    var locale: Locale { Locale(identifier: self == .pt ? "pt_PT" : "en_GB") }
}

enum AppTheme: String, Codable, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
}

struct Preferences: Codable, Equatable {
    var language: AppLanguage = .pt
    var theme: AppTheme = .system
    var soundEnabled = true
    var musicEnabled = true
    var hapticsEnabled = true
    var notificationsEnabled = true
    /// Reminders chirp like a pocket game instead of the system sound.
    var retroReminderSound = true
    var demoMode = false
    var iCloudSync = true
    /// The app version that last asked for a review, so each asks once.
    var reviewedVersion = ""

    init() {}

    /// Tolerates saves written before a field existed.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        language = try c.decodeIfPresent(AppLanguage.self, forKey: .language) ?? .pt
        theme = try c.decodeIfPresent(AppTheme.self, forKey: .theme) ?? .system
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? true
        musicEnabled = try c.decodeIfPresent(Bool.self, forKey: .musicEnabled) ?? true
        hapticsEnabled = try c.decodeIfPresent(Bool.self, forKey: .hapticsEnabled) ?? true
        notificationsEnabled = try c.decodeIfPresent(Bool.self, forKey: .notificationsEnabled) ?? true
        retroReminderSound = try c.decodeIfPresent(Bool.self, forKey: .retroReminderSound) ?? true
        demoMode = try c.decodeIfPresent(Bool.self, forKey: .demoMode) ?? false
        iCloudSync = try c.decodeIfPresent(Bool.self, forKey: .iCloudSync) ?? true
        reviewedVersion = try c.decodeIfPresent(String.self, forKey: .reviewedVersion) ?? ""
    }

    var speed: Double { demoMode ? 60 : 1 }
}

/// How the pet was when the player last closed the app on this device.
struct AwayMark: Codable, Equatable {
    var petID: UUID
    var date: Date
    var needs: Needs
}

/// Saved game and preferences, kept in the App Group so the widget reads
/// exactly what the app wrote: the pet, and the language to describe it in.
struct SharedStore {

    static let appGroup = "group.dev.ividi.ividigotchi"
    private static let saveKey = "game.save.v1"
    private static let unreadableKey = "game.save.unreadable"
    private static let remoteKey = "game.save.remoteCare"
    private static let preferencesKey = "preferences.v1"
    private static let awayKey = "away.mark"

    let defaults: UserDefaults

    init(defaults: UserDefaults? = nil) {
        self.defaults = defaults ?? UserDefaults(suiteName: Self.appGroup) ?? .standard
    }

    /// Changes every time the widget or Siri writes the save. Cheap to read,
    /// so the app can check it before each of its own writes.
    var remoteCareCount: Int { defaults.integer(forKey: Self.remoteKey) }

    func saveRemoteCare(_ save: GameSave) {
        self.save(save)
        defaults.set(remoteCareCount + 1, forKey: Self.remoteKey)
    }

    /// Left behind when the app closes and taken back when it opens, so the
    /// absence is measured from the app's own last look and not from the
    /// last tap on the widget.
    func saveAwayMark(_ mark: AwayMark) {
        guard let data = try? JSONEncoder().encode(mark) else { return }
        defaults.set(data, forKey: Self.awayKey)
    }

    func takeAwayMark() -> AwayMark? {
        guard let data = defaults.data(forKey: Self.awayKey) else { return nil }
        defaults.removeObject(forKey: Self.awayKey)
        return try? JSONDecoder().decode(AwayMark.self, from: data)
    }

    func loadSave() -> GameSave? {
        guard let data = defaults.data(forKey: Self.saveKey) else { return nil }
        if let save = try? JSONDecoder().decode(GameSave.self, from: data) { return save }
        // Kept aside before a fresh game overwrites it, so it can be rescued.
        if defaults.data(forKey: Self.unreadableKey) == nil {
            defaults.set(data, forKey: Self.unreadableKey)
        }
        return nil
    }

    func save(_ save: GameSave) {
        guard let data = try? JSONEncoder().encode(save) else { return }
        defaults.set(data, forKey: Self.saveKey)
    }

    /// Until the player picks a language, the app and the widget follow the
    /// device's.
    func loadPreferences() -> Preferences {
        guard let data = defaults.data(forKey: Self.preferencesKey),
              let prefs = try? JSONDecoder().decode(Preferences.self, from: data)
        else {
            var fresh = Preferences()
            fresh.language = .matching()
            return fresh
        }
        return prefs
    }

    func save(_ preferences: Preferences) {
        guard let data = try? JSONEncoder().encode(preferences) else { return }
        defaults.set(data, forKey: Self.preferencesKey)
    }
}
