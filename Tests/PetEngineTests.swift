import XCTest
@testable import iVidigotchy

final class PetEngineTests: XCTestCase {

    func testClockMovingBackDoesNotCountTheSameTimeTwice() {
        var (engine, clock) = Fixture.hatchedEngine()
        let original = engine.state
        clock.advance(by: -3600)
        XCTAssertTrue(engine.update().isEmpty)
        XCTAssertEqual(engine.state, original)
        clock.advance(by: 3660)
        engine.update()
        XCTAssertEqual(engine.state.age, 60)
    }

    func testAClockPutRightDoesNotFreezeThePet() {
        var (engine, clock) = Fixture.hatchedEngine()
        clock.advance(by: 3600)
        engine.update()
        let age = engine.state.age
        // It was a year ahead; now it tells the right time.
        clock.advance(by: -365 * 86_400)
        XCTAssertTrue(engine.update().isEmpty)
        XCTAssertEqual(engine.state.age, age, "Nothing is lived twice")
        clock.advance(by: 600)
        engine.update()
        XCTAssertEqual(engine.state.age, age + 600, accuracy: 1)
    }

    func testForecastAnnouncesGrowingUp() {
        let (engine, clock) = Fixture.hatchedEngine()
        let grown = Forecast.upcoming(for: engine.state, speed: 1, from: clock.now).first { $0.alert == .grown }
        XCTAssertEqual(grown?.date.timeIntervalSince(clock.now) ?? 0, LifeStage.baby.duration, accuracy: 600)
    }

    func testTiltFollowsTheScreen() {
        // Right side of the screen lower than the left, however it is held.
        XCTAssertEqual(CatchStarsScene.tilt(x: 0.5, y: -0.8, facing: .portrait), 0.5)
        XCTAssertEqual(CatchStarsScene.tilt(x: -0.5, y: 0.8, facing: .portraitUpsideDown), 0.5)
        XCTAssertEqual(CatchStarsScene.tilt(x: -0.8, y: -0.5, facing: .landscapeRight), 0.5)
        XCTAssertEqual(CatchStarsScene.tilt(x: 0.8, y: 0.5, facing: .landscapeLeft), 0.5)
    }

    func testBeepsLeadToTheLowestStar() {
        let pet = CGPoint(x: 200, y: 90)
        typealias Guide = CatchStarsScene.Guide
        XCTAssertNil(Guide.toward(stars: [], clouds: [], pet: pet))
        XCTAssertEqual(Guide.toward(stars: [], clouds: [CGPoint(x: 200, y: 300)], pet: pet), .danger,
                       "A cloud is announced even with no star to go for")
        XCTAssertNil(Guide.toward(stars: [], clouds: [CGPoint(x: 200, y: 700)], pet: pet), "Still far away")
        XCTAssertEqual(Guide.toward(stars: [CGPoint(x: 60, y: 300), CGPoint(x: 340, y: 500)], clouds: [], pet: pet), .left)
        XCTAssertEqual(Guide.toward(stars: [CGPoint(x: 60, y: 500), CGPoint(x: 340, y: 300)], clouds: [], pet: pet), .right)
        XCTAssertEqual(Guide.toward(stars: [CGPoint(x: 215, y: 300)], clouds: [], pet: pet), .here)
        // A star already below the pet is gone: the next one counts.
        XCTAssertEqual(Guide.toward(stars: [CGPoint(x: 60, y: 40), CGPoint(x: 340, y: 300)], clouds: [], pet: pet), .right)
        // A cloud about to land on the pet is said before anything else.
        XCTAssertEqual(Guide.toward(stars: [CGPoint(x: 215, y: 400)], clouds: [CGPoint(x: 190, y: 250)], pet: pet), .danger)
        XCTAssertEqual(Guide.toward(stars: [CGPoint(x: 215, y: 400)], clouds: [CGPoint(x: 190, y: 500)], pet: pet), .here,
                       "A cloud behind the star can wait")
        XCTAssertEqual(Guide.toward(stars: [CGPoint(x: 215, y: 400)], clouds: [CGPoint(x: 30, y: 250)], pet: pet), .here,
                       "A cloud falling elsewhere is no danger")
    }

    func testByEarATapAnswersTheBeepInsteadOfMeetingIt() {
        typealias Judgement = RhythmGame.Judgement
        // By eye: on the beat, early or late.
        XCTAssertEqual(Judgement.of(offset: -0.05, byEar: false), .perfect)
        XCTAssertEqual(Judgement.of(offset: 0.15, byEar: false), .good)
        XCTAssertEqual(Judgement.of(offset: 0.3, byEar: false), .miss)
        XCTAssertNil(Judgement.of(offset: 0.4, byEar: false))
        // By ear: the tap answers the beep, or lands a moment before it.
        XCTAssertEqual(Judgement.of(offset: -0.05, byEar: true), .perfect)
        XCTAssertNil(Judgement.of(offset: -0.3, byEar: true))
        XCTAssertEqual(Judgement.of(offset: 0.25, byEar: true), .perfect)
        XCTAssertEqual(Judgement.of(offset: 0.4, byEar: true), .good)
        XCTAssertNil(Judgement.of(offset: 0.5, byEar: true))
        XCTAssertLessThan(CatchStarsGame.goal(level: 1, byEar: true), CatchStarsGame.goal(level: 1))
    }

    func testAMissedBeatDoesNotStealTheNextTaps() {
        // Three quick beats, as in the fast groups of the tune.
        let pattern = [2.10, 2.45, 2.80]
        var heard: [Int: TimeInterval] = [:]
        var judged: Set<Int> = []
        func tap(_ time: TimeInterval) -> (index: Int, judgement: RhythmGame.Judgement)? {
            for i in pattern.indices where pattern[i] <= time { heard[i] = heard[i] ?? pattern[i] }
            let answer = RhythmGame.answer(at: time, pattern: pattern, heard: heard, judged: judged)
            if let answer { judged.insert(answer.index) }
            return answer
        }
        // Slightly ahead of the first beep: it still answers that beat.
        XCTAssertEqual(tap(2.05)?.index, 0)
        XCTAssertEqual(tap(2.70)?.index, 1)
        XCTAssertEqual(tap(3.05)?.index, 2)

        // The first beat is never answered: the second tap belongs to the second beat.
        heard = [:]
        judged = []
        let late = tap(2.70)
        XCTAssertEqual(late?.index, 1)
        XCTAssertEqual(late?.judgement, .perfect)
        XCTAssertEqual(tap(3.05)?.index, 2)
        XCTAssertNil(tap(4.0), "Nothing left to answer")

        // Sound that arrives late (Bluetooth) is answered late, fairly.
        let delayed = RhythmGame.answer(at: 2.55, pattern: [2.10], heard: [0: 2.30], judged: [])
        XCTAssertEqual(delayed?.judgement, .perfect)
    }

    func testHatchingStartsBabyLife() {
        let (engine, _) = Fixture.hatchedEngine()
        XCTAssertEqual(engine.state.stage, .baby)
        XCTAssertEqual(engine.state.name, "Pipo")
        XCTAssertEqual(engine.state.needs, Needs())
    }

    func testEggDoesNotDecay() {
        let clock = ManualClock(Fixture.date(hour: 12))
        var engine = PetEngine(state: PetState(now: clock.now), clock: clock)
        clock.advance(by: 5 * 3600)
        XCTAssertTrue(engine.update().isEmpty)
        XCTAssertEqual(engine.state.needs, Needs())
    }

    func testNeedsDecayOverOneHour() {
        var (engine, clock) = Fixture.hatchedEngine()
        let before = engine.state.needs
        clock.advance(by: 3600)
        engine.update()
        XCTAssertEqual(engine.state.needs.hunger, before.hunger - 8, accuracy: 0.01, "Babies get hungry faster")
        XCTAssertEqual(engine.state.needs.happiness, before.happiness - 4.5, accuracy: 0.01)
        XCTAssertEqual(engine.state.needs.energy, before.energy - 3.5, accuracy: 0.01)
        XCTAssertLessThan(engine.state.needs.hygiene, before.hygiene)
    }

    func testOfflineCatchUpRunsTheMissedTime() {
        var (engine, clock) = Fixture.hatchedEngine(hour: 8)
        clock.advance(by: 6 * 3600)
        let events = engine.update()
        XCTAssertEqual(engine.state.age, 6 * 3600, accuracy: 1)
        XCTAssertEqual(engine.state.lastUpdate, clock.now)
        XCTAssertTrue(events.contains(.pooped))
        XCTAssertTrue(events.contains(.evolved(.child)), "A baby grows into a child after an hour")
        XCTAssertGreaterThan(engine.state.poops, 0)
    }

    func testCatchUpIsCappedAtThirtyDays() {
        var (engine, clock) = Fixture.hatchedEngine()
        clock.advance(by: 400 * 24 * 3600)
        engine.update()
        XCTAssertLessThanOrEqual(engine.state.age, PetEngine.maxCatchUp)
    }

    func testDemoModeRunsSixtyTimesFaster() {
        let clock = ManualClock(Fixture.date(hour: 9))
        var engine = PetEngine(state: PetState(now: clock.now), speed: 60, clock: clock)
        _ = engine.hatch(named: "Demo")
        clock.advance(by: 60)
        engine.update()
        XCTAssertEqual(engine.state.age, 3600, accuracy: 1)
        XCTAssertEqual(engine.state.simClock.timeIntervalSince(clock.now), 3600 - 60, accuracy: 1)
    }

    func testFallsAsleepAtNightAndWakesInTheMorning() {
        var (engine, clock) = Fixture.hatchedEngine(hour: 20)
        clock.advance(by: 2 * 3600)
        let evening = engine.update()
        XCTAssertTrue(evening.contains(.fellAsleep))
        XCTAssertTrue(engine.state.isAsleep)
        XCTAssertEqual(engine.perform(.feed(.riceBall)), .refused(.asleep))
        XCTAssertEqual(engine.perform(.toggleLights), .done)
        clock.advance(by: 11 * 3600)
        let morning = engine.update()
        XCTAssertTrue(morning.contains(.wokeUp))
        XCTAssertFalse(engine.state.isAsleep)
        XCTAssertTrue(engine.state.lightsOn, "Lights come back on in the morning")
    }

    func testSleepingWithTheLightsOnIsACareMistake() {
        var (engine, clock) = Fixture.hatchedEngine(hour: 21)
        clock.advance(by: 105 * 60)
        XCTAssertFalse(engine.update().contains(.lightsMistake), "There is an hour to turn them off")
        clock.advance(by: 30 * 60)
        XCTAssertTrue(engine.update().contains(.lightsMistake))
        XCTAssertEqual(engine.state.upbringing.lightMistakes, 1)
    }

    func testTantrumsAppearAndCanBeDisciplined() {
        var (engine, clock) = Fixture.hatchedEngine(hour: 7)
        engine.state.stage = .child
        engine.state.nextTantrumIn = 30 * 60
        clock.advance(by: 31 * 60)
        XCTAssertTrue(engine.update().contains(.tantrumStarted))
        let discipline = engine.state.needs.discipline
        XCTAssertEqual(engine.perform(.scold), .done)
        XCTAssertFalse(engine.state.isTantrum)
        XCTAssertEqual(engine.state.needs.discipline, discipline + 25, accuracy: 0.01)
    }

    func testIgnoredTantrumCountsAgainstUpbringing() {
        var (engine, clock) = Fixture.hatchedEngine(hour: 7)
        engine.state.stage = .child
        engine.state.isTantrum = true
        clock.advance(by: 80 * 60)
        XCTAssertFalse(engine.update().contains(.tantrumIgnored))
        clock.advance(by: 15 * 60)
        XCTAssertTrue(engine.update().contains(.tantrumIgnored))
        XCTAssertEqual(engine.state.upbringing.careMistakes, 1)
    }

    func testScoldingWithoutReasonMakesItSad() {
        var (engine, _) = Fixture.hatchedEngine()
        let happiness = engine.state.needs.happiness
        XCTAssertEqual(engine.perform(.scold), .refused(.unfair))
        XCTAssertEqual(engine.state.needs.happiness, happiness - 10, accuracy: 0.01)
    }

    func testMealRefusedWhenFull() {
        var (engine, _) = Fixture.hatchedEngine()
        engine.state.needs.hunger = 97
        XCTAssertEqual(engine.perform(.feed(.riceBall)), .refused(.full))
        engine.state.needs.hunger = 40
        XCTAssertEqual(engine.perform(.feed(.riceBall)), .done)
        XCTAssertEqual(engine.state.needs.hunger, 70, accuracy: 0.01)
    }

    func testTooManySnacksHurt() {
        var (engine, _) = Fixture.hatchedEngine()
        let health = engine.state.needs.health
        for _ in 0..<4 { _ = engine.perform(.feed(.cupcake)) }
        XCTAssertTrue(engine.isOverfed)
        XCTAssertLessThan(engine.state.needs.health, health)
        XCTAssertGreaterThan(engine.state.upbringing.weight, 15)
    }

    func testEveryShelfHasFourFoods() {
        for group in FoodGroup.allCases {
            XCTAssertEqual(group.foods.count, 4, "\(group) should offer four foods")
        }
    }

    func testFruitIsHealthyAndTreatsAreNot() {
        var (engine, _) = Fixture.hatchedEngine()
        engine.state.needs.health = 50
        engine.state.needs.hunger = 40
        let other = Food.allCases.first { $0.group == .fruit && $0 != engine.state.favoriteFood }!
        XCTAssertEqual(engine.perform(.feed(other)), .done)
        XCTAssertGreaterThan(engine.state.needs.health, 50)
        XCTAssertEqual(engine.state.recentSnacks, 0, "Fruit never counts as a treat")
    }

    func testTreatsAreWelcomeEvenWhenFull() {
        var (engine, _) = Fixture.hatchedEngine()
        engine.state.needs.hunger = 99
        XCTAssertEqual(engine.perform(.feed(.apple)), .refused(.full))
        XCTAssertEqual(engine.perform(.feed(.iceCream)), .done)
    }

    func testTheFavouriteFoodMakesItHappier() {
        var (engine, _) = Fixture.hatchedEngine()
        let favorite = engine.state.favoriteFood
        XCTAssertEqual(favorite, engine.state.favoriteFood, "The favourite never changes")
        engine.state.needs.hunger = 30
        engine.state.needs.happiness = 40
        XCTAssertEqual(engine.perform(.feed(favorite)), .done)
        XCTAssertEqual(engine.state.needs.happiness, 40 + favorite.effect.happiness + 6, accuracy: 0.01)
    }

    func testCleaningAndBath() {
        var (engine, _) = Fixture.hatchedEngine()
        XCTAssertEqual(engine.perform(.clean), .refused(.nothingToClean))
        engine.state.poops = 3
        engine.state.needs.hygiene = 20
        XCTAssertEqual(engine.perform(.clean), .done)
        XCTAssertEqual(engine.state.poops, 0)
        XCTAssertEqual(engine.perform(.bath), .done)
        XCTAssertEqual(engine.state.needs.hygiene, 100)
    }

    func testPlayingNeedsEnergy() {
        var (engine, _) = Fixture.hatchedEngine()
        engine.state.needs.energy = 5
        XCTAssertFalse(engine.canPlay)
        XCTAssertEqual(engine.perform(.played(won: true)), .refused(.tooTired))
        engine.state.needs.energy = 60
        XCTAssertEqual(engine.perform(.played(won: true)), .done)
        XCTAssertEqual(engine.state.needs.energy, 48, accuracy: 0.01)
    }
}

final class WishBubbleTests: XCTestCase {

    func testBubbleShowsTheMostPressingWish() {
        var pet = PetState(now: Date())
        XCTAssertNil(RoomStage.wish(for: pet), "Eggs want nothing")
        pet.stage = .child
        XCTAssertNil(RoomStage.wish(for: pet), "A content pet has no bubble")
        pet.needs.hunger = 10
        XCTAssertEqual(RoomStage.wish(for: pet), "fork.knife")
        pet.isSick = true
        XCTAssertEqual(RoomStage.wish(for: pet), "pills.fill", "Sickness comes before hunger")
        pet.isAsleep = true
        XCTAssertEqual(RoomStage.wish(for: pet), "lightbulb.fill")
        pet.lightsOn = false
        XCTAssertNil(RoomStage.wish(for: pet), "Asleep in the dark: leave it be")
    }

    func testMostUrgentNeedIgnoresDiscipline() {
        var pet = PetState(now: Date())
        pet.needs.discipline = 0
        pet.needs.hygiene = 30
        XCTAssertEqual(pet.mostUrgentNeed, .hygiene)
        pet.needs.hunger = 10
        XCTAssertEqual(pet.mostUrgentNeed, .hunger)
    }
}
