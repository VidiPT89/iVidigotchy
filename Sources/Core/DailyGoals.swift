import Foundation

/// Small things to do today. Three are picked from the date alone, so every
/// device offers the same ones without talking to each other.
enum DailyGoal: String, Codable, CaseIterable, Identifiable {
    case meals, fruit, play, win, bath, clean, cuddle, favorite
    var id: String { rawValue }

    var target: Int {
        switch self {
        case .meals: return 3
        case .fruit, .play: return 2
        case .cuddle: return 5
        case .win, .bath, .clean, .favorite: return 1
        }
    }

    var symbol: String {
        switch self {
        case .meals: return "fork.knife"
        case .fruit: return "carrot.fill"
        case .play: return "gamecontroller.fill"
        case .win: return "trophy.fill"
        case .bath: return "bathtub.fill"
        case .clean: return "wind"
        case .cuddle: return "hand.tap.fill"
        case .favorite: return "heart.fill"
        }
    }

    static let reward = 15
    static let perDay = 3

    static func picks(forDay day: String) -> [DailyGoal] {
        // FNV-1a: stable across launches and devices, unlike Hasher.
        let seed = day.utf8.reduce(UInt64(0xCBF2_9CE4_8422_2325)) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 }
        var rng = SplitMix64(seed: seed)
        return Array(allCases.shuffled(using: &rng).prefix(perDay))
    }

    /// Which goals a successful action counts towards.
    static func advanced(by action: CareAction, favorite: Food) -> [DailyGoal] {
        switch action {
        case .feed(let food):
            var goals: [DailyGoal] = food == favorite ? [.favorite] : []
            if food.group == .meals { goals.append(.meals) }
            if food.group == .fruit { goals.append(.fruit) }
            return goals
        case .played(let won): return won ? [.play, .win] : [.play]
        case .bath: return [.bath]
        case .clean: return [.clean]
        case .caress: return [.cuddle]
        case .medicine, .toggleLights, .scold: return []
        }
    }
}

struct DailyProgress: Codable, Equatable {
    /// Local calendar day, "2026-12-16".
    var day = ""
    var counts: [String: Int] = [:]
    /// Days in a row with every goal done. Missing a day only restarts it.
    var streak = 0
    var lastFullDay = ""

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        day = c.value(.day, or: day)
        counts = c.value(.counts, or: counts)
        streak = c.value(.streak, or: streak)
        lastFullDay = c.value(.lastFullDay, or: lastFullDay)
    }

    static func key(for date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Progress as it stands on `date`: yesterday's counts are worth nothing.
    func on(_ date: Date, calendar: Calendar = .current) -> DailyProgress {
        let today = Self.key(for: date, calendar: calendar)
        guard day != today else { return self }
        var fresh = self
        fresh.day = today
        fresh.counts = [:]
        let yesterday = calendar.date(byAdding: .day, value: -1, to: date).map { Self.key(for: $0, calendar: calendar) }
        if lastFullDay != today, lastFullDay != yesterday { fresh.streak = 0 }
        return fresh
    }

    var goals: [DailyGoal] { DailyGoal.picks(forDay: day) }
    func count(_ goal: DailyGoal) -> Int { min(goal.target, counts[goal.rawValue] ?? 0) }
    func isDone(_ goal: DailyGoal) -> Bool { count(goal) >= goal.target }
    var completed: Int { goals.filter(isDone).count }
    var isFull: Bool { completed == goals.count }

    struct Payout: Equatable {
        var finished: [DailyGoal] = []
        var coins = 0
        var fullDay = false
    }

    /// Counts an action and returns what it just earned.
    mutating func register(_ advanced: [DailyGoal], on date: Date, calendar: Calendar = .current) -> Payout {
        self = on(date, calendar: calendar)
        var payout = Payout()
        let wasFull = isFull
        for goal in advanced where goals.contains(goal) && !isDone(goal) {
            counts[goal.rawValue, default: 0] += 1
            if isDone(goal) {
                payout.finished.append(goal)
                payout.coins += DailyGoal.reward
            }
        }
        // A day counts once, even if the clock is moved back to repeat it.
        if isFull, !wasFull, lastFullDay != day {
            lastFullDay = day
            streak += 1
            payout.fullDay = true
            payout.coins += 20 + 2 * min(streak, 5)
        }
        return payout
    }
}
