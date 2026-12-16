import Foundation

// MARK: - Family

/// A past pet, small enough to travel with the save through iCloud.
struct FamilyRecord: Codable, Equatable, Identifiable {
    var id: UUID
    var name: String
    var stage: LifeStage
    var form: AdultForm?
    var bornAt: Date
    var endedAt: Date
    var age: TimeInterval
    var reason: FarewellReason
}

/// Something that happened while only the widget or Siri was around. The app
/// plays it back the next time it opens, so no evolution goes unseen.
struct PendingEvent: Codable, Equatable {
    var petID: UUID
    var event: PetEvent
    var date: Date
}

// MARK: - Shared rules

struct CareResult: Equatable {
    var outcome: ActionOutcome
    var overfed = false
    var daily = DailyProgress.Payout()
}

/// What playing means for the saved game, whoever is asking: the app, the
/// widget or Siri. Nothing here knows about sounds or screens.
extension GameSave {

    static let maxFamily = 200

    /// Brings the pet up to now.
    mutating func settle(speed: Double, clock: Clock) -> [PetEvent] {
        var engine = PetEngine(state: pet, speed: speed, clock: clock)
        let events = engine.update()
        pet = engine.state
        noteForm(at: clock.now)
        return events
    }

    /// Applies one action to the pet, the counters and today's goals.
    mutating func perform(_ action: CareAction, speed: Double, clock: Clock) -> CareResult {
        var engine = PetEngine(state: pet, speed: speed, clock: clock)
        var result = CareResult(outcome: engine.perform(action))
        pet = engine.state
        guard result.outcome.succeeded else { return result }
        switch action {
        case .feed(let food):
            result.overfed = food.isTreat && engine.isOverfed
            switch food.group {
            case .meals: stats.meals += 1
            case .fruit: stats.fruits += 1
            case .treats: stats.snacks += 1
            }
        case .bath: stats.baths += 1
        case .clean: stats.cleanings += 1
        case .medicine: stats.medicines += 1
        case .caress: stats.caresses += 1
        case .played(let won):
            stats.gamesPlayed += 1
            if won { stats.gamesWon += 1 }
        case .toggleLights, .scold: break
        }
        result.daily = daily.register(DailyGoal.advanced(by: action, favorite: pet.favoriteFood), on: clock.now)
        household.coins += result.daily.coins
        stats.coinsEarned += result.daily.coins
        return result
    }

    /// Care given without opening the app. Whatever happened on the way is
    /// queued instead of lost.
    mutating func performRemotely(_ care: QuickCare, speed: Double, clock: Clock) -> CareResult {
        // This device may be days behind: until the app has looked at iCloud,
        // the save must not pass for the newest one.
        if syncedRevision == nil { syncedRevision = revision }
        let events = settle(speed: speed, clock: clock)
        pending += events.filter(\.isMemorable).map { PendingEvent(petID: pet.id, event: $0, date: pet.simClock) }
        modifiedAt = clock.now
        // A widget or a notification can be out of date. A tap that came too
        // late, or twice, must not undo the care or upset the pet.
        switch care {
        case .lights where !pet.isAsleep || !pet.lightsOn: return CareResult(outcome: .done)
        case .medicine where !pet.isSick: return CareResult(outcome: .refused(.notSick))
        case .teach where !pet.isTantrum: return CareResult(outcome: .refused(.unfair))
        default: break
        }
        let result = perform(care.action(for: pet), speed: speed, clock: clock)
        if result.outcome.succeeded, care == .medicine {
            pending.append(PendingEvent(petID: pet.id, event: .recovered, date: pet.simClock))
        }
        return result
    }

    // MARK: Family and forms

    /// Remembers the current adult form in the collection.
    mutating func noteForm(at date: Date) {
        guard let form = pet.form, forms[form.rawValue] == nil else { return }
        forms[form.rawValue] = date
    }

    /// Coins a pet leaves behind after a long life.
    static func legacy(of pet: PetState) -> Int {
        guard pet.farewell == .oldAge else { return 0 }
        return pet.form?.isRare == true ? 100 : 50
    }

    /// The egg that follows the current pet, carrying the family line.
    func nextEgg(now: Date) -> PetState {
        var egg = PetState(now: now, seed: UInt64(now.timeIntervalSince1970))
        egg.routine = pet.routine
        egg.heritage = pet.form ?? pet.heritage
        egg.generation = pet.generation + 1
        return egg
    }

    mutating func remember(_ records: [FamilyRecord]) {
        let known = Set(family.map(\.id))
        // What an explicit reset erased stays erased.
        let erased = resetAt ?? .distantPast
        family += records.filter { !known.contains($0.id) && $0.endedAt > erased }
        family.sort { $0.endedAt > $1.endedAt }
        if family.count > Self.maxFamily { family.removeLast(family.count - Self.maxFamily) }
        for record in family {
            guard let form = record.form, forms[form.rawValue] == nil else { continue }
            forms[form.rawValue] = record.endedAt
        }
    }

    /// Memories only ever add up: whichever save wins, nothing is forgotten.
    mutating func mergeMemories(from other: GameSave) {
        guard resetAt == other.resetAt else { return }
        remember(other.family)
        forms.merge(other.forms) { min($0, $1) }
        bestScores.merge(other.bestScores) { max($0, $1) }
        gameWins.merge(other.gameWins) { max($0, $1) }
    }

    // MARK: Records

    /// Stores a score and says whether it beats an earlier one.
    mutating func noteScore(_ score: Int, game: String) -> Bool {
        let best = bestScores[game]
        guard score > (best ?? 0) else { return false }
        bestScores[game] = score
        return best != nil
    }

    mutating func noteWin(game: String) { gameWins[game, default: 0] += 1 }

    /// Every three wins a game gets a little harder, up to five.
    func level(of game: String) -> Int { min(5, 1 + (gameWins[game] ?? 0) / 3) }
}

// MARK: - Quick care

/// The one-tap care offered outside the app.
enum QuickCare: String, CaseIterable {
    case feed, clean, medicine, lights, bath, teach

    var symbol: String {
        switch self {
        case .feed: return "fork.knife"
        case .clean: return "wind"
        case .medicine: return "pills.fill"
        case .lights: return "lightbulb.slash.fill"
        case .bath: return "bathtub.fill"
        case .teach: return "graduationcap.fill"
        }
    }

    func action(for pet: PetState) -> CareAction {
        switch self {
        case .feed:
            let favorite = pet.favoriteFood
            return .feed(favorite.group == .meals ? favorite : .riceBall)
        case .clean: return .clean
        case .medicine: return .medicine
        case .lights: return .toggleLights
        case .bath: return .bath
        case .teach: return .scold
        }
    }

    /// What would help right now, most pressing first. Every suggestion is
    /// something the pet will accept.
    static func suggestions(for pet: PetState) -> [QuickCare] {
        guard pet.isAlive, pet.stage != .egg else { return [] }
        var list: [QuickCare] = []
        if pet.isSick { list.append(.medicine) }
        if pet.isAsleep {
            if pet.lightsOn { list.append(.lights) }
            return list
        }
        if pet.isTantrum { list.append(.teach) }
        if pet.poops > 0 { list.append(.clean) }
        if pet.needs.hunger < 70 { list.append(.feed) }
        if pet.needs.hygiene < 50 { list.append(.bath) }
        return list
    }
}
