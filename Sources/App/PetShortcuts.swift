import AppIntents

/// "How is my pet?" without opening the app.
struct PetStatusIntent: AppIntent {
    static let title: LocalizedStringResource = "How is my pet?"
    static let description = IntentDescription("Tells you how your pet feels and what it needs most.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: "\(PetSpeech.status())")
    }
}

struct FeedPetIntent: AppIntent {
    static let title: LocalizedStringResource = "Feed my pet"
    static let description = IntentDescription("Gives your pet a meal.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: "\(PetSpeech.care(.feed))")
    }
}

struct CleanPetIntent: AppIntent {
    static let title: LocalizedStringResource = "Clean up after my pet"
    static let description = IntentDescription("Tidies up the room.")

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        .result(dialog: "\(PetSpeech.care(.clean))")
    }
}

struct PetShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: PetStatusIntent(),
                    phrases: ["How is my pet in \(.applicationName)", "Check on \(.applicationName)"],
                    shortTitle: "How is my pet?", systemImageName: "pawprint.fill")
        AppShortcut(intent: FeedPetIntent(),
                    phrases: ["Feed my pet in \(.applicationName)", "Feed \(.applicationName)"],
                    shortTitle: "Feed my pet", systemImageName: "fork.knife")
        AppShortcut(intent: CleanPetIntent(),
                    phrases: ["Clean up in \(.applicationName)"],
                    shortTitle: "Clean up after my pet", systemImageName: "wind")
    }
}

/// What gets said back, in the language chosen in the app.
@MainActor
enum PetSpeech {

    static func status(store: SharedStore = SharedStore(), clock: Clock = SystemClock()) -> String {
        let preferences = store.loadPreferences()
        let language = preferences.language
        guard var save = store.loadSave(), save.pet.stage != .egg else { return Strings.t("widget.noPet", language) }
        // Only looking: the result is never stored, so nothing is lost.
        _ = save.settle(speed: preferences.speed, clock: clock)
        guard save.pet.isAlive else { return Strings.t("widget.gone", language) }
        let pet = save.pet
        let need = pet.mostUrgentNeed
        return String(format: Strings.t("siri.status", language), pet.name,
                      Strings.t("mood.\(pet.mood.rawValue)", language).lowercased(with: language.locale),
                      Strings.t("need.\(need.rawValue)", language).lowercased(with: language.locale), Int(pet.needs[need]))
    }

    static func care(_ care: QuickCare, store: SharedStore = SharedStore(), clock: Clock = SystemClock()) -> String {
        let language = store.loadPreferences().language
        guard let result = RemoteCare.perform(care, store: store, clock: clock), let pet = store.loadSave()?.pet else {
            let gone = store.loadSave()?.pet.isAlive == false
            return Strings.t(gone ? "widget.gone" : "widget.noPet", language)
        }
        RemoteCare.announce(store: store)
        // It may have said goodbye while the time was catching up.
        guard pet.isAlive else { return Strings.t("widget.gone", language) }
        switch result.outcome {
        case .done: return String(format: Strings.t("siri.\(care.rawValue)", language), pet.name)
        case .refused(let reason): return Strings.t("refusal.\(reason.rawValue)", language)
        }
    }
}
