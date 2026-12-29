import XCTest

/// Reads the home screen the way VoiceOver does. Screenshots and unit tests
/// cannot see a picture that has no name.
@MainActor
final class AccessibilityUITests: XCTestCase {

    private func launch(_ extra: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSkipSplash", "YES", "-qaStage", "child", "-qaLang", "en", "-qaMood", "hungry"] + extra
        app.launch()
        XCTAssertTrue(app.buttons["Settings"].waitForExistence(timeout: 20))
        return app
    }

    func testEveryMeterSaysWhatItMeasures() {
        let app = launch()
        for need in ["Hunger", "Happiness", "Energy", "Hygiene", "Health", "Discipline"] {
            let meter = app.otherElements.matching(NSPredicate(format: "label BEGINSWITH %@ AND label ENDSWITH 'percent'", need + ":"))
            XCTAssertEqual(meter.count, 1, "\(need) meter has no spoken value")
        }
    }

    /// The pieces inside (the cent sign, the leaf) still show up in this
    /// tree even though VoiceOver skips them, so only the names are checked.
    func testCoinsAndChipsAreReadAsWords() {
        let app = launch()
        let named = NSPredicate(format: "label IN %@", ["480 coins", "Child"])
        XCTAssertEqual(app.otherElements.matching(named).count, 2)
    }

    /// Every sheet: nothing without a name, and no button that only
    /// answers on its letters.
    func testSheetsHaveNamesAndButtonsOfFullSize() throws {
        for sheet in ["games", "shop", "album", "stats", "settings"] {
            let app = XCUIApplication()
            app.launchArguments = ["-qaSkipSplash", "YES", "-qaStage", "adult", "-qaLang", "en", "-qaSheet", sheet]
            app.launch()
            XCTAssertTrue(app.buttons["Close"].waitForExistence(timeout: 20), sheet)
            try app.performAccessibilityAudit(for: [.sufficientElementDescription, .hitRegion])
            app.terminate()
        }
    }

    func testNothingOnTheHomeScreenLacksADescription() throws {
        let app = launch()
        try app.performAccessibilityAudit(for: [.sufficientElementDescription, .trait])
    }
}
