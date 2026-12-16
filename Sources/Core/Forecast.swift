import Foundation

/// Looks ahead to find when each need will next want attention, so local
/// notifications can be booked for the right moment instead of guessed.
enum Forecast {

    /// Most pressing first: when several would land together, the top one speaks.
    enum Alert: String, CaseIterable {
        case critical, sick, hungry, tantrum, dirty, sleepy, bored, grown

        var urgency: Int { Self.allCases.firstIndex(of: self) ?? 0 }
    }

    struct Item: Equatable {
        let alert: Alert
        let date: Date
    }

    /// Runs a copy of the pet forward (the real one is never touched) and
    /// records the first moment each alert condition becomes true.
    static func upcoming(for pet: PetState, speed: Double, from now: Date,
                         horizon: TimeInterval = 24 * 3600) -> [Item] {
        guard pet.stage != .egg, pet.isAlive, speed > 0 else { return [] }
        var engine = PetEngine(state: pet, speed: speed)
        let step: TimeInterval = 10 * 60
        var elapsed: TimeInterval = 0
        var found: [Alert: Date] = [:]
        var active = Set(Alert.allCases.filter { isActive($0, pet, since: pet.stage) })

        while elapsed < horizon, engine.state.isAlive, found.count < Alert.allCases.count {
            let interval = min(step, horizon - elapsed)
            _ = engine.simulate(seconds: interval)
            elapsed += interval
            guard engine.state.isAlive else { break }
            for alert in Alert.allCases where found[alert] == nil {
                let on = isActive(alert, engine.state, since: pet.stage)
                // Only a need that goes from fine to not-fine is worth a ping.
                if on, !active.contains(alert) {
                    found[alert] = now.addingTimeInterval(elapsed / speed)
                }
                if on { active.insert(alert) } else { active.remove(alert) }
            }
        }
        return sorted(found.map { Item(alert: $0.key, date: $0.value) })
    }

    /// Keeps the night quiet: what would ring while the household sleeps
    /// waits for the morning, where only the most pressing alert is kept.
    /// Bedtime itself still rings, because that is when the light goes off.
    static func respectingTheNight(_ items: [Item], routine: Routine, calendar: Calendar = .current) -> [Item] {
        var kept: [Item] = []
        var mornings: [Date: Alert] = [:]
        for item in items {
            guard item.alert != .sleepy, routine.isNight(item.date, calendar: calendar) else {
                kept.append(item)
                continue
            }
            let morning = routine.nextWake(after: item.date, calendar: calendar)
            if let current = mornings[morning], current.urgency <= item.alert.urgency { continue }
            mornings[morning] = item.alert
        }
        return sorted(kept + mornings.map { Item(alert: $0.value, date: $0.key) })
    }

    private static func sorted(_ items: [Item]) -> [Item] {
        items.sorted { ($0.date, $0.alert.urgency) < ($1.date, $1.alert.urgency) }
    }

    /// `stage` is the one the player last saw.
    private static func isActive(_ alert: Alert, _ pet: PetState, since stage: LifeStage) -> Bool {
        switch alert {
        case .critical: return pet.isCritical
        case .hungry: return pet.needs.hunger < 20
        case .bored: return pet.needs.happiness < 20
        case .dirty: return pet.poops >= 2
        case .sleepy: return pet.isAsleep && pet.lightsOn
        case .sick: return pet.isSick
        case .tantrum: return pet.isTantrum
        case .grown: return pet.stage > stage
        }
    }
}

// MARK: - Weather

/// Purely visual weather for the window and garden. Deterministic, so every
/// screen agrees and it changes on its own every few hours.
enum Weather: String, CaseIterable {
    case sunny, cloudy, rainy, snowy

    static func at(_ date: Date, calendar: Calendar = .current) -> Weather {
        let day = calendar.ordinality(of: .day, in: .year, for: date) ?? 1
        let block = calendar.component(.hour, from: date) / 6
        let month = calendar.component(.month, from: date)
        var rng = SplitMix64(seed: UInt64(day * 4 + block))
        let roll = Int(rng.next() % 100)
        let winter = month == 12 || month <= 2
        if roll < 50 { return .sunny }
        if roll < 75 { return .cloudy }
        if roll < 92 || !winter { return .rainy }
        return .snowy
    }
}

/// Where the sun is: 0 at midnight, 0.5 at noon.
enum DayCycle {
    static func phase(_ date: Date, calendar: Calendar = .current) -> Double {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        let minutes = Double((parts.hour ?? 0) * 60 + (parts.minute ?? 0))
        return minutes / 1440
    }

    /// 0 in the dark of night, 1 in full daylight, with soft dawns and dusks.
    static func daylight(_ date: Date, calendar: Calendar = .current) -> Double {
        let hour = phase(date, calendar: calendar) * 24
        switch hour {
        case ..<6: return 0
        case 6..<8: return (hour - 6) / 2
        case 8..<19: return 1
        case 19..<21: return 1 - (hour - 19) / 2
        default: return 0
        }
    }
}
