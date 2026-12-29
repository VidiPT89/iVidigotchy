import SwiftData
import XCTest
@testable import iVidigotchy

final class RoutineTests: XCTestCase {

    func testNightFollowsTheChosenHours() {
        var routine = Routine()
        XCTAssertFalse(routine.isNight(Fixture.date(hour: 21, minute: 59)))
        XCTAssertTrue(routine.isNight(Fixture.date(hour: 22)))
        XCTAssertTrue(routine.isNight(Fixture.date(hour: 6, minute: 59)))
        XCTAssertFalse(routine.isNight(Fixture.date(hour: 7)))
        routine.bedHour = 0
        routine.wakeHour = 9
        XCTAssertFalse(routine.isNight(Fixture.date(hour: 23)))
        XCTAssertTrue(routine.isNight(Fixture.date(hour: 0)))
        XCTAssertFalse(routine.isNight(Fixture.date(hour: 9)))
    }

    func testUnsupportedHoursFallBackToTheDefaults() throws {
        let routine = try JSONDecoder().decode(Routine.self, from: Data(#"{"bedHour":13,"wakeHour":99,"gentle":true}"#.utf8))
        XCTAssertEqual(routine.bedHour, 22)
        XCTAssertEqual(routine.wakeHour, 7)
        XCTAssertTrue(routine.gentle)
    }

    func testGentleModeNeverLosesThePet() {
        var (engine, clock) = Fixture.hatchedEngine()
        engine.state.routine.gentle = true
        engine.state.stage = .adult
        clock.advance(by: 3 * 24 * 3600)
        let events = engine.update()
        XCTAssertTrue(events.contains(.gotSick), "It still needs care")
        XCTAssertTrue(engine.state.isAlive)
        XCTAssertFalse(engine.state.isCritical)
    }

    func testAWeekendAwayIsSurvivable() {
        var (engine, clock) = Fixture.hatchedEngine(hour: 19)
        engine.state.stage = .child
        clock.advance(by: 61 * 3600)
        engine.update()
        XCTAssertTrue(engine.state.isAlive)
    }

    func testMedicineWorksDuringSleep() {
        var (engine, _) = Fixture.hatchedEngine()
        engine.state.isAsleep = true
        engine.state.isSick = true
        XCTAssertEqual(engine.perform(.medicine), .done)
        XCTAssertTrue(engine.state.isAsleep)
    }

    func testADaytimeNapIsNobodysFault() {
        var (engine, clock) = Fixture.hatchedEngine(hour: 9)
        engine.state.needs.energy = 2
        clock.advance(by: 4 * 3600)
        engine.update()
        XCTAssertEqual(engine.state.upbringing.lightMistakes, 0)
    }

    // MARK: Quiet nights

    func testNightAlertsWaitForTheMorningAndOnlyTheWorstIsKept() {
        let items: [Forecast.Item] = [
            .init(alert: .sleepy, date: Fixture.date(hour: 22)),
            .init(alert: .hungry, date: Fixture.date(hour: 23)),
            .init(alert: .sick, date: Fixture.date(hour: 23, minute: 30)),
            .init(alert: .dirty, date: Fixture.date(hour: 15)),
        ]
        let quiet = Forecast.respectingTheNight(items, routine: Routine())
        XCTAssertEqual(quiet.map(\.alert), [.dirty, .sleepy, .sick])
        XCTAssertEqual(quiet.last?.date, Fixture.date(hour: 7).addingTimeInterval(24 * 3600))
    }

    func testForecastWarnsBeforeTheFarewell() {
        let (engine, clock) = Fixture.hatchedEngine(hour: 9)
        let items = Forecast.upcoming(for: engine.state, speed: 1, from: clock.now, horizon: NotificationHorizon.value)
        let warning = items.first { $0.alert == .critical }
        XCTAssertNotNil(warning)
        var copy = engine
        _ = copy.simulate(seconds: warning!.date.timeIntervalSince(clock.now) + 12 * 3600)
        XCTAssertTrue(copy.state.isAlive, "The warning leaves time to act")
    }

    func testForecastKnowsWhenATantrumComes() {
        var (engine, clock) = Fixture.hatchedEngine(hour: 9)
        engine.state.stage = .child
        engine.state.nextTantrumIn = 3600
        let items = Forecast.upcoming(for: engine.state, speed: 1, from: clock.now)
        XCTAssertNotNil(items.first { $0.alert == .tantrum })
    }
}

private enum NotificationHorizon { static let value: TimeInterval = 4 * 24 * 3600 }

final class DailyGoalTests: XCTestCase {

    private let noon = Fixture.date(hour: 12)

    func testThreeDifferentGoalsThatNeverChangeWithinADay() {
        for day in 1...28 {
            let goals = DailyGoal.picks(forDay: String(format: "2026-12-%02d", day))
            XCTAssertEqual(Set(goals).count, 3)
            XCTAssertEqual(goals, DailyGoal.picks(forDay: String(format: "2026-12-%02d", day)))
        }
    }

    /// Finishes every goal of the given day.
    private func finish(_ daily: inout DailyProgress, on date: Date) -> Int {
        var coins = 0
        for goal in daily.on(date).goals {
            for _ in 0..<goal.target { coins += daily.register([goal], on: date).coins }
        }
        return coins
    }

    func testGoalsPayOnceAndAFullDayPaysABonus() {
        var daily = DailyProgress()
        XCTAssertEqual(finish(&daily, on: noon), 3 * DailyGoal.reward + 22)
        XCTAssertTrue(daily.isFull)
        XCTAssertEqual(daily.streak, 1)
        XCTAssertEqual(finish(&daily, on: noon), 0)
    }

    func testStreakGrowsDailyAndRestartsAfterAGap() {
        var daily = DailyProgress()
        _ = finish(&daily, on: noon)
        _ = finish(&daily, on: noon.addingTimeInterval(86_400))
        XCTAssertEqual(daily.streak, 2)
        XCTAssertEqual(daily.on(noon.addingTimeInterval(2 * 86_400)).streak, 2, "Today is still open")
        XCTAssertEqual(daily.on(noon.addingTimeInterval(3 * 86_400)).streak, 0)
    }

    func testEveryDailyGoalCanBeReachedByAnAction() {
        let actions: [CareAction] = [.feed(.riceBall), .feed(.apple), .played(won: true), .bath, .clean, .caress]
        let reached = Set(actions.flatMap { DailyGoal.advanced(by: $0, favorite: .riceBall) })
        XCTAssertEqual(reached, Set(DailyGoal.allCases))
    }
}

final class FamilyTests: XCTestCase {

    private func record(_ name: String, form: AdultForm? = .sunny, ended: TimeInterval = 1_000) -> FamilyRecord {
        FamilyRecord(id: UUID(), name: name, stage: .senior, form: form, bornAt: Date(timeIntervalSince1970: 0),
                     endedAt: Date(timeIntervalSince1970: ended), age: ended, reason: .oldAge)
    }

    func testTheNextEggCarriesTheFamilyLine() {
        var save = GameSave(now: Date())
        save.pet.form = .luna
        save.pet.routine.gentle = true
        let egg = save.nextEgg(now: Date())
        XCTAssertEqual(egg.heritage, .luna)
        XCTAssertEqual(egg.generation, 2)
        XCTAssertTrue(egg.routine.gentle)
        var engine = PetEngine(state: egg)
        _ = engine.hatch(named: "Filho")
        XCTAssertGreaterThan(engine.state.needs.discipline, Needs().discipline)
    }

    func testHeritageColoursTheYoungButNotAdults() {
        XCTAssertNotEqual(PetAppearance.of(stage: .baby, form: nil), .of(stage: .baby, form: nil, heritage: .luna))
        XCTAssertEqual(PetAppearance.of(stage: .adult, form: .ember), .of(stage: .adult, form: .ember, heritage: .luna))
    }

    func testMemoriesAddUpWhicheverSaveWins() {
        var a = GameSave(now: Date()), b = GameSave(now: Date())
        a.remember([record("A", form: .astro)])
        b.remember([record("B", form: .ember)])
        a.bestScores = ["rhythm": 90]
        b.bestScores = ["rhythm": 120, "sequence": 40]
        a.mergeMemories(from: b)
        a.mergeMemories(from: b)
        XCTAssertEqual(Set(a.family.map(\.name)), ["A", "B"])
        XCTAssertEqual(Set(a.forms.keys), ["astro", "ember"])
        XCTAssertEqual(a.bestScores, ["rhythm": 120, "sequence": 40])
    }

    func testAResetKeepsOldMemoriesOut() {
        var old = GameSave(now: Date())
        old.remember([record("Antigo")])
        var fresh = GameSave(now: Date())
        fresh.resetAt = Date(timeIntervalSince1970: 5_000)
        fresh.mergeMemories(from: old)
        fresh.remember(old.family)
        XCTAssertTrue(fresh.family.isEmpty)
        XCTAssertTrue(fresh.forms.isEmpty)
    }

    func testOnlyALongLifeLeavesCoins() {
        var pet = PetState(now: Date())
        XCTAssertEqual(GameSave.legacy(of: pet), 0)
        pet.farewell = .neglect
        XCTAssertEqual(GameSave.legacy(of: pet), 0)
        pet.farewell = .oldAge
        pet.form = .pebble
        XCTAssertEqual(GameSave.legacy(of: pet), 50)
        pet.form = .astro
        XCTAssertEqual(GameSave.legacy(of: pet), 100)
    }
}

/// The widget and Siri working on the same save as the app.
@MainActor
final class RemoteCareTests: XCTestCase {

    private let suite = "ividigotchy.tests.remote"
    private var store: SharedStore!
    private var clock: ManualClock!
    private var model: AppModel!
    private var container: ModelContainer!

    override func setUp() async throws {
        UserDefaults(suiteName: suite)!.removePersistentDomain(forName: suite)
        store = SharedStore(defaults: UserDefaults(suiteName: suite))
        clock = ManualClock(Fixture.date(hour: 12))
        model = AppModel(store: store, clock: clock)
        model.preferences.iCloudSync = false
        model.preferences.notificationsEnabled = false
        container = try ModelContainer(for: JournalEntry.self, AlbumEntry.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        model.attach(container.mainContext)
        model.hatch(named: "Pipo")
    }

    private func journalKeys() throws -> [String] {
        try container.mainContext.fetch(FetchDescriptor<JournalEntry>()).map(\.key)
    }

    override func tearDown() async throws {
        UserDefaults(suiteName: suite)!.removePersistentDomain(forName: suite)
    }

    func testCareFromTheWidgetReachesTheApp() {
        model.mutate { $0.pet.needs.hunger = 20 }
        clock.advance(by: 60)
        XCTAssertEqual(RemoteCare.perform(.feed, store: store, clock: clock)?.outcome, .done)
        XCTAssertLessThan(model.pet.needs.hunger, 25)
        model.takeRemoteCare()
        XCTAssertGreaterThan(model.pet.needs.hunger, 35, "Even the lightest favourite meal fills it")
        XCTAssertEqual(model.stats.meals, 1)
    }

    func testTickingNeverOverwritesWidgetCare() {
        model.mutate { $0.pet.needs.hunger = 20 }
        clock.advance(by: 5)
        RemoteCare.perform(.feed, store: store, clock: clock)
        for _ in 0..<12 { clock.advance(by: 1); model.tick() }
        XCTAssertEqual(model.stats.meals, 1)
        XCTAssertEqual(store.loadSave()?.stats.meals, 1)
    }

    func testAnEvolutionSeenOnlyByTheWidgetIsStillRevealed() {
        clock.advance(by: LifeStage.baby.duration + 120)
        RemoteCare.perform(.bath, store: store, clock: clock)
        XCTAssertEqual(store.loadSave()?.pending.map(\.event), [.evolved(.child)])
        model.takeRemoteCare()
        XCTAssertEqual(model.evolvedTo, .child)
        XCTAssertTrue(model.save.pending.isEmpty)
        XCTAssertEqual(store.loadSave()?.pending, [])
    }

    func testAFarewellSeenOnlyByTheWidgetIsRememberedOnce() {
        model.mutate {
            $0.pet.stage = .senior
            $0.pet.form = .sunny
            $0.pet.stageAge = LifeStage.senior.duration - 30
        }
        let coins = model.household.coins
        clock.advance(by: 120)
        XCTAssertEqual(RemoteCare.perform(.bath, store: store, clock: clock)?.outcome, .refused(.notHatched))
        model.takeRemoteCare()
        XCTAssertFalse(model.pet.isAlive)
        XCTAssertEqual(model.save.family.map(\.name), ["Pipo"])
        XCTAssertEqual(model.household.coins, coins + 50)
        model.tick()
        XCTAssertEqual(model.household.coins, coins + 50)
        XCTAssertNil(RemoteCare.perform(.feed, store: store, clock: clock))
    }

    func testAColdLaunchPlaysWhatTheWidgetQueued() throws {
        model.mutate {
            $0.pet.stage = .senior
            $0.pet.form = .sunny
            $0.pet.stageAge = LifeStage.senior.duration - 30
        }
        let coins = model.household.coins
        clock.advance(by: 120)
        RemoteCare.perform(.bath, store: store, clock: clock)
        // Killed in the meantime: a new model loads the queue from disk.
        let reopened = AppModel(store: store, clock: clock)
        reopened.takeRemoteCare()
        XCTAssertEqual(reopened.save.pending.count, 1, "It waits until the journal can be written")
        reopened.attach(container.mainContext)
        reopened.takeRemoteCare()
        XCTAssertEqual(reopened.household.coins, coins + 50)
        XCTAssertEqual(reopened.save.family.map(\.name), ["Pipo"])
        XCTAssertTrue(try journalKeys().contains("event.farewell"))
        reopened.startNewEgg()
        reopened.hatch(named: "Filho")
        XCTAssertTrue(reopened.save.pending.isEmpty)
        XCTAssertTrue(reopened.pet.isAlive)
        XCTAssertEqual(reopened.save.family.count, 1, "The new pet is not archived with the old one")
    }

    func testAWidgetTapOnAStaleDeviceNeverBeatsRealProgress() {
        let stale = model.save
        var phone = stale
        phone.household.coins = 900
        phone.modifiedAt = clock.now.addingTimeInterval(2 * 86_400)
        clock.advance(by: 3 * 86_400)
        RemoteCare.perform(.feed, store: store, clock: clock)
        let tablet = store.loadSave()!
        XCTAssertTrue(tablet.shouldAdopt(phone), "Two days of play beat one tap")
        XCTAssertFalse(phone.shouldAdopt(tablet))
        // With nobody else ahead, the tap stands.
        XCTAssertFalse(tablet.shouldAdopt(stale))
    }

    func testOpeningAnIdleDeviceNeverBeatsRealProgress() {
        model.perform(.caress)
        var phone = model.save
        phone.household.coins = 900
        phone.modifiedAt = clock.now.addingTimeInterval(3600)
        // Two hours later the tablet is opened and nothing is done on it.
        clock.advance(by: 2 * 3600)
        model.tick()
        XCTAssertGreaterThan(model.pet.lastUpdate, phone.modifiedAt!)
        XCTAssertTrue(model.save.shouldAdopt(phone), "Only what the player did counts, not the clock ticking")
        XCTAssertFalse(phone.shouldAdopt(model.save))
    }

    /// A model that listens to iCloud saves, fed by hand.
    private func syncedModel() -> AppModel {
        var preferences = store.loadPreferences()
        preferences.iCloudSync = true
        store.save(preferences)
        let synced = AppModel(store: store, clock: clock)
        synced.attach(container.mainContext)
        return synced
    }

    func testAnOlderCloudSaveDoesNotUndoCareFromTheWidget() {
        let synced = syncedModel()
        synced.mutate { $0.pet.needs.hunger = 20 }
        var remote = synced.save
        remote.household.coins += 1
        clock.advance(by: 60)
        RemoteCare.perform(.feed, store: store, clock: clock)
        // The cloud speaks before the app has looked at what the widget did.
        synced.adopt(remote)
        XCTAssertEqual(store.loadSave()?.stats.meals, 1)
        XCTAssertEqual(synced.stats.meals, 1)
    }

    func testAResetOnAnotherDeviceClearsTheAlbumAndJournalHere() throws {
        let synced = syncedModel()
        var past = PetState(now: clock.now)
        past.name = "Mochi"
        past.stage = .senior
        past.farewell = .oldAge
        container.mainContext.insert(AlbumEntry(pet: past, endedAt: clock.now))
        container.mainContext.insert(JournalEntry(date: clock.now, petID: past.id, key: "event.hatched",
                                                  arguments: ["Mochi"], symbol: "sparkles"))
        clock.advance(by: 60)
        var remote = GameSave(now: clock.now)
        remote.resetAt = clock.now
        // A life that ended here after that reset, while this device was offline.
        var later = past
        later.id = UUID()
        later.name = "Novo"
        container.mainContext.insert(AlbumEntry(pet: later, endedAt: clock.now.addingTimeInterval(3600)))
        try container.mainContext.save()
        synced.adopt(remote)
        XCTAssertEqual(try container.mainContext.fetch(FetchDescriptor<AlbumEntry>()).map(\.name), ["Novo"])
        try container.mainContext.delete(model: AlbumEntry.self)
        XCTAssertEqual(synced.pet.stage, .egg, "The fresh egg took over")
        XCTAssertTrue(try container.mainContext.fetch(FetchDescriptor<AlbumEntry>()).isEmpty)
        XCTAssertTrue(try journalKeys().isEmpty)
        XCTAssertFalse(synced.save.family.contains { $0.name == "Mochi" },
                       "Or the old family would travel back to the device that erased it")
    }

    func testPlayingInTheAppAfterAWidgetTapCountsAsProgress() {
        clock.advance(by: 3600)
        RemoteCare.perform(.feed, store: store, clock: clock)
        model.perform(.caress)
        XCTAssertNil(model.save.syncedRevision)
        XCTAssertEqual(model.save.revision, clock.now)
    }

    func testAnActionInTheAppKeepsTheWidgetsCare() {
        model.mutate { $0.pet.needs.hunger = 20 }
        RemoteCare.perform(.feed, store: store, clock: clock)
        model.perform(.caress)
        XCTAssertEqual(model.stats.meals, 1)
        XCTAssertEqual(model.stats.caresses, 1)
    }

    func testTheAwaySummaryCountsFromWhenTheAppClosedAndNotFromTheWidget() {
        model.sceneBecameActive()
        model.awaySummary = nil
        let hunger = model.pet.needs.hunger
        model.sceneWentToBackground()
        clock.advance(by: 2 * 3600)
        RemoteCare.perform(.feed, store: store, clock: clock)
        clock.advance(by: 60)

        let reopened = AppModel(store: store, clock: clock)
        reopened.sceneBecameActive()
        let summary = reopened.awaySummary
        XCTAssertEqual(summary?.duration ?? 0, 2 * 3600 + 60, accuracy: 1)
        XCTAssertEqual(summary?.before.hunger ?? -1, hunger, accuracy: 0.01, "As the player last saw it")
        reopened.sceneWentToBackground()
    }

    func testAShortLookAwayShowsNoSummary() {
        model.sceneBecameActive()
        model.awaySummary = nil
        model.sceneWentToBackground()
        clock.advance(by: 5 * 60)
        RemoteCare.perform(.feed, store: store, clock: clock)
        model.sceneBecameActive()
        XCTAssertNil(model.awaySummary)
        model.sceneWentToBackground()
    }

    func testCareOnAnotherDeviceIsNotToldAsAnAbsenceHere() {
        let synced = syncedModel()
        synced.mutate { $0.pet.needs.hunger = 40 }
        store.saveAwayMark(AwayMark(petID: synced.pet.id, date: clock.now, needs: synced.pet.needs))
        clock.advance(by: 3 * 24 * 3600)
        // The same pet, looked after on the other device a moment ago.
        var remote = synced.save
        remote.pet.needs.hunger = 90
        remote.modifiedAt = clock.now
        synced.adopt(remote)
        XCTAssertEqual(synced.pet.needs.hunger, 90, "The other device is ahead")
        XCTAssertNil(store.takeAwayMark(), "What this device last saw no longer applies")
    }

    func testAnEggLeavesNoMark() {
        let fresh = AppModel(store: store, clock: clock)
        fresh.resetEverything()
        fresh.sceneBecameActive()
        fresh.sceneWentToBackground()
        XCTAssertNil(store.takeAwayMark())
    }

    func testAMarkLeftForAnotherPetIsIgnored() {
        store.saveAwayMark(AwayMark(petID: UUID(), date: clock.now.addingTimeInterval(-3600), needs: Needs()))
        model.sceneBecameActive()
        XCTAssertNil(model.awaySummary)
        XCTAssertNil(store.takeAwayMark(), "Taken once, never read again")
        model.sceneWentToBackground()
    }

    func testTappingLightsOffTwiceKeepsThemOff() {
        model.mutate { $0.pet.isAsleep = true; $0.pet.needs.energy = 30 }
        RemoteCare.perform(.lights, store: store, clock: clock)
        RemoteCare.perform(.lights, store: store, clock: clock)
        XCTAssertEqual(store.loadSave()?.pet.lightsOn, false)
    }

    func testALateTapNeverUpsetsThePet() {
        let happiness = model.pet.needs.happiness
        for care in [QuickCare.medicine, .teach] {
            XCTAssertEqual(RemoteCare.perform(care, store: store, clock: clock)?.outcome.succeeded, false)
        }
        XCTAssertEqual(store.loadSave()?.pet.needs.happiness, happiness)
    }

    func testEveryReminderButtonAnswersItsReminder() {
        let needs: [(Forecast.Alert, (inout PetState) -> Void, (PetState) -> Bool)] = [
            (.sick, { $0.isSick = true }, { !$0.isSick }),
            (.tantrum, { $0.isTantrum = true }, { !$0.isTantrum }),
            (.hungry, { $0.needs.hunger = 15 }, { $0.needs.hunger > 30 }),
            (.dirty, { $0.poops = 2 }, { $0.poops == 0 }),
            (.sleepy, { $0.isAsleep = true }, { !$0.lightsOn }),
        ]
        for (alert, cause, isSolved) in needs {
            model.mutate { cause(&$0.pet) }
            for care in alert.care { RemoteCare.perform(care, store: store, clock: clock) }
            XCTAssertEqual(store.loadSave().map { isSolved($0.pet) }, true, "\(alert)")
        }
        RemoteCare.answer("com.apple.UNNotificationDefaultActionIdentifier", store: store, clock: clock)
        XCTAssertNotNil(store.loadSave(), "Opening the app from a reminder is not a kind of care")
    }

    func testSiriKnowsWhenThePetLeftDuringTheRequest() {
        model.mutate {
            $0.pet.stage = .senior
            $0.pet.stageAge = LifeStage.senior.duration - 30
        }
        clock.advance(by: 120)
        XCTAssertEqual(PetSpeech.care(.feed, store: store, clock: clock), Strings.t("widget.gone", model.language))
    }

    func testABackgroundLaunchChangesNothing() {
        let before = store.loadSave()
        clock.advance(by: 7200)
        AppModel(store: store, clock: clock).sceneWentToBackground()
        XCTAssertEqual(store.loadSave(), before)
    }

    func testSuggestionsAreAlwaysAccepted() {
        var pet = model.pet
        for asleep in [false, true] {
            pet.isAsleep = asleep
            pet.isSick = true
            pet.poops = 2
            pet.needs.hunger = 30
            pet.needs.hygiene = 20
            let list = QuickCare.suggestions(for: pet)
            XCTAssertFalse(list.isEmpty)
            for care in list {
                var engine = PetEngine(state: pet, clock: clock)
                XCTAssertEqual(engine.perform(care.action(for: pet)), .done, "\(care) asleep: \(asleep)")
            }
        }
    }

    func testAskingSiriNeverChangesTheGame() {
        let before = store.loadSave()
        clock.advance(by: 7200)
        XCTAssertTrue(PetSpeech.status(store: store, clock: clock).contains("Pipo"))
        XCTAssertEqual(store.loadSave(), before)
    }

    func testRoutineSurvivesAResetAndIsSaved() {
        var routine = Routine()
        routine.bedHour = 0
        model.setRoutine(routine)
        XCTAssertEqual(store.loadSave()?.pet.routine, routine)
        model.resetEverything()
        XCTAssertEqual(model.pet.routine, routine)
    }

    func testRecordsAndLevels() {
        func play(_ score: Int, won: Bool) {
            let id = UUID()
            model.activeGameID = id
            model.mutate { $0.pet.needs.energy = 100 }
            model.finishGame(id: id, game: .rhythm, score: score, won: won)
        }
        play(80, won: false)
        XCTAssertFalse(model.newRecord, "A first score has nothing to beat")
        play(120, won: true)
        XCTAssertTrue(model.newRecord)
        play(100, won: true)
        XCTAssertFalse(model.newRecord)
        XCTAssertEqual(model.save.bestScores["rhythm"], 120)
        XCTAssertEqual(model.save.level(of: "rhythm"), 1)
        play(100, won: true)
        XCTAssertEqual(model.save.level(of: "rhythm"), 2)
        XCTAssertEqual(model.save.level(of: "sequence"), 1)
    }

    func testReviewIsAskedOncePerVersion() {
        XCTAssertTrue(model.shouldAskForReview(version: "1.1.0"))
        XCTAssertFalse(model.shouldAskForReview(version: "1.1.0"))
        XCTAssertTrue(model.shouldAskForReview(version: "1.2.0"))
    }

    func testLanguageFollowsTheDeviceUntilChosen() {
        XCTAssertEqual(AppLanguage.matching(["pt-PT", "en"]), .pt)
        XCTAssertEqual(AppLanguage.matching(["pt-BR"]), .pt)
        XCTAssertEqual(AppLanguage.matching(["fr-FR", "pt-PT"]), .en)
        XCTAssertEqual(AppLanguage.matching([]), .en)
    }
}
