import Foundation

// MARK: - Rooms

enum Room: String, Codable, CaseIterable, Identifiable {
    case living, kitchen, bedroom, bathroom, garden
    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .living: return "sofa.fill"
        case .kitchen: return "fork.knife"
        case .bedroom: return "bed.double.fill"
        case .bathroom: return "bathtub.fill"
        case .garden: return "tree.fill"
        }
    }

    /// Rooms with walls take the wallpaper; the kitchen and bathroom are tiled.
    var usesWallpaper: Bool { self == .living || self == .bedroom }
}

// MARK: - Shop

enum ShopCategory: String, CaseIterable, Identifiable {
    case hats, decor, wallpapers
    var id: String { rawValue }
}

struct ShopItem: Identifiable, Equatable {
    let id: String
    let category: ShopCategory
    let price: Int
    /// Decor only: the room it lives in, and the SF Symbol it is drawn with.
    /// Hats and wallpapers have drawings of their own.
    var room: Room?
    var symbol: String?

    static let catalog: [ShopItem] = [
        // Hats are drawn on the pet by the renderer.
        ShopItem(id: "hat.bow", category: .hats, price: 40),
        ShopItem(id: "hat.cap", category: .hats, price: 60),
        ShopItem(id: "hat.flower", category: .hats, price: 70),
        ShopItem(id: "hat.party", category: .hats, price: 90),
        ShopItem(id: "hat.straw", category: .hats, price: 80),
        ShopItem(id: "hat.beanie", category: .hats, price: 110),
        ShopItem(id: "hat.headphones", category: .hats, price: 120),
        ShopItem(id: "hat.wizard", category: .hats, price: 180),
        ShopItem(id: "hat.crown", category: .hats, price: 250),

        ShopItem(id: "decor.plant", category: .decor, price: 30, room: .living, symbol: "leaf.fill"),
        ShopItem(id: "decor.lamp", category: .decor, price: 50, room: .living, symbol: "lamp.floor.fill"),
        ShopItem(id: "decor.sofa", category: .decor, price: 110, room: .living, symbol: "sofa.fill"),
        ShopItem(id: "decor.painting", category: .decor, price: 80, room: .living, symbol: "photo.artframe"),
        ShopItem(id: "decor.tv", category: .decor, price: 140, room: .living, symbol: "tv.fill"),
        ShopItem(id: "decor.cups", category: .decor, price: 40, room: .kitchen, symbol: "cup.and.saucer.fill"),
        ShopItem(id: "decor.carrot", category: .decor, price: 50, room: .kitchen, symbol: "carrot.fill"),
        ShopItem(id: "decor.books", category: .decor, price: 60, room: .bedroom, symbol: "books.vertical.fill"),
        ShopItem(id: "decor.teddy", category: .decor, price: 70, room: .bedroom, symbol: "teddybear.fill"),
        ShopItem(id: "decor.duck", category: .decor, price: 40, room: .bathroom, symbol: "bird.fill"),
        ShopItem(id: "decor.flower", category: .decor, price: 60, room: .bathroom, symbol: "camera.macro"),
        ShopItem(id: "decor.tree", category: .decor, price: 90, room: .garden, symbol: "tree.fill"),
        ShopItem(id: "decor.fish", category: .decor, price: 100, room: .garden, symbol: "fish.fill"),
        ShopItem(id: "decor.tent", category: .decor, price: 160, room: .garden, symbol: "tent.fill"),

        ShopItem(id: "wall.warm", category: .wallpapers, price: 0),
        ShopItem(id: "wall.stripes", category: .wallpapers, price: 60),
        ShopItem(id: "wall.dots", category: .wallpapers, price: 60),
        ShopItem(id: "wall.hearts", category: .wallpapers, price: 90),
        ShopItem(id: "wall.clouds", category: .wallpapers, price: 90),
        ShopItem(id: "wall.stars", category: .wallpapers, price: 120),
        ShopItem(id: "wall.forest", category: .wallpapers, price: 120),
    ]

    static func item(_ id: String) -> ShopItem? { catalog.first { $0.id == id } }
}

// MARK: - Household

/// Everything the player owns, which outlives any single pet.
struct Household: Codable, Equatable {
    var coins = 50
    var owned: Set<String> = ["wall.warm"]
    var hat: String?
    var wallpaper = "wall.warm"

    enum PurchaseResult: Equatable { case bought, alreadyOwned, notEnoughCoins, unknownItem }

    mutating func buy(_ id: String) -> PurchaseResult {
        guard let item = ShopItem.item(id) else { return .unknownItem }
        guard !owned.contains(id) else { return .alreadyOwned }
        guard coins >= item.price else { return .notEnoughCoins }
        coins -= item.price
        owned.insert(id)
        if item.category == .wallpapers { wallpaper = id }
        if item.category == .hats { hat = id }
        return .bought
    }

    func decor(in room: Room) -> [ShopItem] {
        ShopItem.catalog.filter { $0.room == room && owned.contains($0.id) }
    }

    /// Coins earned from a mini-game score.
    static func reward(forScore score: Int, won: Bool, level: Int = 1) -> Int {
        max(1, score / 2) + (won ? 10 + 2 * (level - 1) : 0)
    }
}

// MARK: - Stats

struct LifetimeStats: Codable, Equatable {
    var petsRaised = 0
    var meals = 0
    var snacks = 0
    var fruits = 0
    var baths = 0
    var cleanings = 0
    var medicines = 0
    var caresses = 0
    var gamesPlayed = 0
    var gamesWon = 0
    var coinsEarned = 0
    var longestLife: TimeInterval = 0
}

// MARK: - Achievements

enum Achievement: String, CaseIterable, Identifiable, Codable {
    case firstHatch, firstSteps, grownUp, goldenYears, rareForm
    case tidy, gamer, saver, shopper, weekOld, perfectCare, fashion, healthy
    case fullDay, weekStreak, family, allForms

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .firstHatch: return "oval.portrait.fill"
        case .firstSteps: return "figure.walk"
        case .grownUp: return "arrow.up.forward.circle.fill"
        case .goldenYears: return "hourglass"
        case .rareForm: return "sparkles"
        case .tidy: return "bubbles.and.sparkles.fill"
        case .gamer: return "gamecontroller.fill"
        case .saver: return "dollarsign.circle.fill"
        case .shopper: return "bag.fill"
        case .weekOld: return "calendar"
        case .perfectCare: return "heart.circle.fill"
        case .fashion: return "crown.fill"
        case .healthy: return "carrot.fill"
        case .fullDay: return "checklist.checked"
        case .weekStreak: return "flame.fill"
        case .family: return "figure.2.and.child.holdinghands"
        case .allForms: return "square.grid.3x3.fill"
        }
    }

    func isMet(in save: GameSave) -> Bool {
        let (pet, household, stats) = (save.pet, save.household, save.stats)
        switch self {
        case .firstHatch: return stats.petsRaised >= 1
        case .firstSteps: return pet.stage >= .child
        case .grownUp: return pet.stage >= .adult
        case .goldenYears: return pet.stage == .senior
        case .rareForm: return pet.form?.isRare == true
        case .tidy: return stats.cleanings >= 20
        case .gamer: return stats.gamesWon >= 10
        case .saver: return household.coins >= 300
        case .shopper: return household.owned.count >= 6
        case .weekOld: return pet.ageInDays >= 7
        case .perfectCare:
            return pet.stage != .egg && NeedKind.allCases.filter { $0 != .discipline }
                .allSatisfy { pet.needs[$0] >= 90 }
        case .fashion: return household.hat != nil
        case .healthy: return stats.fruits >= 15
        case .fullDay: return save.daily.streak >= 1
        case .weekStreak: return save.daily.streak >= 7
        case .family: return pet.generation >= 3 && pet.stage != .egg
        case .allForms: return AdultForm.allCases.allSatisfy { save.forms[$0.rawValue] != nil }
        }
    }
}

// MARK: - Save file

struct GameSave: Codable, Equatable {
    var pet: PetState
    var household = Household()
    var stats = LifetimeStats()
    var achievements: [String: Date] = [:]
    var hasOnboarded = false
    var daily = DailyProgress()
    /// Adult forms ever raised, with the date each was first seen.
    var forms: [String: Date] = [:]
    var family: [FamilyRecord] = []
    var bestScores: [String: Int] = [:]
    var gameWins: [String: Int] = [:]
    var pending: [PendingEvent] = []
    /// Explicit reset wins over any save from before that reset.
    var resetAt: Date?
    /// Player changes can happen between simulation ticks.
    var modifiedAt: Date?
    /// Set while only the widget or Siri has touched this save: how recent it
    /// was before that, which is what counts when devices are compared.
    var syncedRevision: Date?

    /// How recent the player's progress is. The simulation clock moves on
    /// its own every second, so it only counts before the first action:
    /// otherwise a device left untouched for a day would pass for the newest
    /// just by being opened.
    var revision: Date { syncedRevision ?? modifiedAt ?? pet.lastUpdate }

    init(now: Date) {
        pet = PetState(now: now, seed: UInt64(now.timeIntervalSince1970))
    }

    /// Whether a save from another device should replace this one: the
    /// most recently played pet wins, a fresh egg never overwrites a pet,
    /// and a pet already said goodbye to never comes back over a new egg.
    func shouldAdopt(_ remote: GameSave) -> Bool {
        guard remote != self else { return false }
        let localReset = resetAt ?? .distantPast
        let remoteReset = remote.resetAt ?? .distantPast
        if localReset != remoteReset { return remoteReset > localReset }
        guard remote.hasOnboarded else { return false }
        if !hasOnboarded { return true }
        if pet.stage == .egg, remote.pet.stage != .egg { return remote.pet.isAlive }
        if remote.pet.stage == .egg, pet.stage != .egg, pet.isAlive { return false }
        return remote.revision > revision
    }

    /// Unlocks anything newly earned and returns it, for the toast.
    mutating func refreshAchievements(now: Date) -> [Achievement] {
        var fresh: [Achievement] = []
        for achievement in Achievement.allCases where achievements[achievement.rawValue] == nil {
            if achievement.isMet(in: self) {
                achievements[achievement.rawValue] = now
                fresh.append(achievement)
            }
        }
        return fresh
    }
}

// MARK: - Tolerant decoding

extension Household {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        coins = c.value(.coins, or: coins)
        owned = c.value(.owned, or: owned)
        hat = try? c.decodeIfPresent(String.self, forKey: .hat)
        wallpaper = c.value(.wallpaper, or: wallpaper)
    }
}

extension LifetimeStats {
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init()
        petsRaised = c.value(.petsRaised, or: petsRaised)
        meals = c.value(.meals, or: meals)
        snacks = c.value(.snacks, or: snacks)
        fruits = c.value(.fruits, or: fruits)
        baths = c.value(.baths, or: baths)
        cleanings = c.value(.cleanings, or: cleanings)
        medicines = c.value(.medicines, or: medicines)
        caresses = c.value(.caresses, or: caresses)
        gamesPlayed = c.value(.gamesPlayed, or: gamesPlayed)
        gamesWon = c.value(.gamesWon, or: gamesWon)
        coinsEarned = c.value(.coinsEarned, or: coinsEarned)
        longestLife = c.value(.longestLife, or: longestLife)
    }
}

extension GameSave {
    /// Only the pet is essential; without it the file is not a save.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let pet = try c.decode(PetState.self, forKey: .pet)
        self.init(now: pet.lastUpdate)
        self.pet = pet
        household = c.value(.household, or: household)
        stats = c.value(.stats, or: stats)
        achievements = c.value(.achievements, or: achievements)
        hasOnboarded = c.value(.hasOnboarded, or: hasOnboarded)
        daily = c.value(.daily, or: daily)
        forms = c.value(.forms, or: forms)
        family = c.value(.family, or: family)
        bestScores = c.value(.bestScores, or: bestScores)
        gameWins = c.value(.gameWins, or: gameWins)
        pending = c.value(.pending, or: pending)
        // A date that cannot be read is no reason to lose the pet.
        resetAt = try? c.decodeIfPresent(Date.self, forKey: .resetAt)
        modifiedAt = try? c.decodeIfPresent(Date.self, forKey: .modifiedAt)
        syncedRevision = try? c.decodeIfPresent(Date.self, forKey: .syncedRevision)
    }
}
