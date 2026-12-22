import XCTest

/// End-to-end smoke tests for the onboarding gate and the four-tab shell.
/// Keeps the suite small and fast — the deterministic core is covered by unit tests.
final class WordOfTheDayUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    override func tearDownWithError() throws {
        // Stop the app between tests so the next test's launch isn't racing to
        // terminate a still-running instance — that race is what intermittently
        // surfaced as a "Failed to terminate …" launch failure on CI.
        app?.terminate()
        app = nil
    }

    /// Walk the three intro pages and the language picker (English pre-selected)
    /// up to the first calibration deck.
    private func advanceToCalibration() {
        let next = app.buttons["Next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(next.waitForExistence(timeout: 3))
        next.tap()

        let choose = app.buttons["Choose languages"]
        XCTAssertTrue(choose.waitForExistence(timeout: 5))
        choose.tap()

        let cont = app.buttons["Continue"]
        XCTAssertTrue(cont.waitForExistence(timeout: 5))
        cont.tap()
    }

    func test_skipOnboarding_reachesTodayTab() throws {
        app.launchArguments += ["-UITestResetOnboarding"]
        app.launch()

        advanceToCalibration()

        // Skip the deck into the self-assessment picker, keep the default level.
        let skip = app.buttons["Skip swiping, set my level"]
        XCTAssertTrue(skip.waitForExistence(timeout: 5))
        skip.tap()

        let cont = app.buttons["Continue"]
        XCTAssertTrue(cont.waitForExistence(timeout: 5))
        cont.tap()

        // Today tab should show the daily word chrome.
        let todayTab = app.tabBars.buttons["Discover"]
        XCTAssertTrue(todayTab.waitForExistence(timeout: 5))
        XCTAssertTrue(todayTab.isSelected)
        XCTAssertTrue(app.staticTexts["WORD OF THE DAY"].waitForExistence(timeout: 5))
    }

    func test_bilingualOnboarding_selfAssessBoth_pagesTodayPerLanguage() throws {
        app.launchArguments += ["-UITestResetOnboarding"]
        app.launch()

        let next = app.buttons["Next"]
        XCTAssertTrue(next.waitForExistence(timeout: 5))
        next.tap()
        XCTAssertTrue(next.waitForExistence(timeout: 3))
        next.tap()

        let choose = app.buttons["Choose languages"]
        XCTAssertTrue(choose.waitForExistence(timeout: 5))
        choose.tap()

        // English is pre-selected; add Japanese, then continue.
        let japanese = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Japanese")).firstMatch
        XCTAssertTrue(japanese.waitForExistence(timeout: 5))
        japanese.tap()
        app.buttons["Continue"].tap()

        // Each language: skip the deck and keep the default self-assessed level.
        for language in ["ENGLISH", "JAPANESE"] {
            XCTAssertTrue(app.staticTexts["DO YOU KNOW THIS \(language) WORD?"].waitForExistence(timeout: 5))
            app.buttons["Skip swiping, set my level"].tap()
            let cont = app.buttons["Continue"]
            XCTAssertTrue(cont.waitForExistence(timeout: 5))
            cont.tap()
        }

        // Today shows the per-language pager, English page first…
        XCTAssertTrue(app.tabBars.buttons["Discover"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["WORD OF THE DAY · ENGLISH"].waitForExistence(timeout: 5))

        // …and paging left renders the Japanese word page.
        app.swipeLeft()
        XCTAssertTrue(app.staticTexts["WORD OF THE DAY · JAPANESE"].waitForExistence(timeout: 5))
    }

    func test_calibrationDeck_swipeRight_advancesProgress() throws {
        app.launchArguments += ["-UITestResetOnboarding"]
        app.launch()

        advanceToCalibration()

        XCTAssertTrue(app.staticTexts["DO YOU KNOW THIS WORD?"].waitForExistence(timeout: 5))
        let progress = app.staticTexts.matching(NSPredicate(format: "label MATCHES %@", "^[0-9]+ of [0-9]+$")).firstMatch
        XCTAssertTrue(progress.waitForExistence(timeout: 3))
        XCTAssertTrue(progress.label.hasPrefix("0 of "))

        // Drag the top card right past the commit threshold (110pt).
        let center = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42))
        let offRight = app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.42))
        center.press(forDuration: 0.15, thenDragTo: offRight)

        XCTAssertTrue(
            app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "1 of ")).firstMatch
                .waitForExistence(timeout: 4)
        )
    }

    func test_starWord_appearsInPractice() throws {
        app.launchArguments += ["-UITestResetOnboarding", "-UITestSkipOnboarding"]
        app.launch()

        let star = app.buttons["Bookmark word"]
        XCTAssertTrue(star.waitForExistence(timeout: 5))
        star.tap()
        app.buttons["Done"].tap()
        XCTAssertTrue(app.buttons["Manage bookmark"].waitForExistence(timeout: 3))

        app.tabBars.buttons["Collections"].tap()
        XCTAssertTrue(app.navigationBars["Collections"].waitForExistence(timeout: 3))
        app.staticTexts["All saved"].tap()
        XCTAssertTrue(app.navigationBars["All saved"].waitForExistence(timeout: 5))
        XCTAssertGreaterThan(app.cells.count, 0)
    }

    func test_studySession_revealAndGradeGood_finishes() throws {
        let app = XCUIApplication()
        app.launchArguments += ["-UITestResetOnboarding", "-UITestSkipOnboarding"]
        app.launch()

        XCTAssertTrue(app.buttons["Bookmark word"].waitForExistence(timeout: 5))
        app.buttons["Bookmark word"].tap()
        app.buttons["Done"].tap()

        app.tabBars.buttons["Collections"].tap()
        XCTAssertTrue(app.navigationBars["Collections"].waitForExistence(timeout: 3))

        let study = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Study'")).firstMatch
        XCTAssertTrue(study.waitForExistence(timeout: 5))
        study.tap()

        XCTAssertTrue(app.buttons["Reveal"].waitForExistence(timeout: 5))
        app.buttons["Reveal"].tap()
        let good = app.buttons["Good — grade your recall"]
        XCTAssertTrue(good.waitForExistence(timeout: 5))
        good.tap()

        XCTAssertTrue(app.staticTexts["All caught up"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        XCTAssertTrue(app.navigationBars["Collections"].waitForExistence(timeout: 3))
    }

    func test_settings_preservesUpstreamAttribution() throws {
        app.launchArguments += ["-UITestResetOnboarding", "-UITestSkipOnboarding"]
        app.launch()
        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        let attribution = app.staticTexts["Upstream source & attribution"]
        scrollToElement(attribution, in: app, maxSwipes: 20)
        XCTAssertTrue(attribution.exists)
        XCTAssertFalse(app.buttons["Support & feedback"].exists)
        XCTAssertFalse(app.buttons["Privacy policy"].exists)
    }

    func test_heartAndCollectionFiling() throws {
        app.launchArguments += ["-UITestResetOnboarding", "-UITestSkipOnboarding"]
        app.launch()
        let heart = app.buttons["Favorite word"]
        XCTAssertTrue(heart.waitForExistence(timeout: 5))
        heart.tap()
        XCTAssertTrue(app.buttons["Remove favorite"].exists)
        XCTAssertTrue(app.buttons["Bookmark word"].exists)
        app.buttons["Bookmark word"].tap()
        let field = app.textFields["collection-name-field"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        XCTAssertTrue(field.waitForExistence(timeout: 5), "Filing sheet must survive keyboard focus")
        field.typeText("Poetic words\n")
        XCTAssertTrue(app.switches["Poetic words"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        app.tabBars.buttons["Collections"].tap()
        XCTAssertTrue(app.staticTexts["Poetic words"].waitForExistence(timeout: 5))
        app.staticTexts["Poetic words"].tap()
        XCTAssertTrue(app.navigationBars["Poetic words"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Remove favorite"].exists)
    }

    func test_editorialScreenshots() throws {
        app.launchArguments += ["-UITestResetOnboarding", "-UITestSkipOnboarding", "-UITestForceLexical"]
        app.launch()
        let discover = app.tabBars.buttons["Discover"]
        XCTAssertTrue(discover.waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["WORD OF THE DAY"].waitForExistence(timeout: 5))
        capture("01-discover")

        let save = app.buttons["Bookmark word"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        save.tap()
        XCTAssertTrue(app.textFields["collection-name-field"].waitForExistence(timeout: 5))
        capture("06-bookmark-sheet")
        let name = app.textFields["collection-name-field"]
        name.tap()
        XCTAssertTrue(name.waitForExistence(timeout: 5), "Filing sheet must survive keyboard focus")
        name.typeText("Beautiful words")
        let create = app.buttons["collection-create-and-add"]
        XCTAssertTrue(create.waitForExistence(timeout: 5))
        create.tap()
        XCTAssertTrue(app.switches["Beautiful words"].waitForExistence(timeout: 5))
        app.buttons["Done"].tap()
        app.tabBars.buttons["Collections"].tap()
        XCTAssertTrue(app.navigationBars["Collections"].waitForExistence(timeout: 5))
        capture("02-collections")

        app.tabBars.buttons["Explore"].tap()
        XCTAssertTrue(app.staticTexts["The library"].waitForExistence(timeout: 5))
        capture("03-explore")
        let affection = app.buttons["volume-love"]
        XCTAssertTrue(affection.waitForExistence(timeout: 5))
        affection.tap()
        let selectedVolume = app.staticTexts["selected-volume-title"]
        XCTAssertTrue(selectedVolume.waitForExistence(timeout: 5))
        let affectionSelected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Of affection"), object: selectedVolume)
        XCTAssertEqual(XCTWaiter.wait(for: [affectionSelected], timeout: 5), .completed)
        let emotion = app.buttons["volume-emotion"]
        XCTAssertTrue(emotion.waitForExistence(timeout: 5))
        emotion.tap()
        let emotionSelected = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "The human heart"), object: selectedVolume)
        XCTAssertEqual(XCTWaiter.wait(for: [emotionSelected], timeout: 5), .completed)

        let open = app.buttons["Open volume"]
        scrollToElement(open, in: app, maxSwipes: 3)
        XCTAssertTrue(open.waitForExistence(timeout: 5))
        open.tap()
        let method = app.staticTexts["explore-retrieval-method"]
        XCTAssertTrue(method.waitForExistence(timeout: 10))
        let lexical = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Definition matches · lexical preview"), object: method)
        XCTAssertEqual(XCTWaiter.wait(for: [lexical], timeout: 20), .completed)
        XCTAssertTrue(app.staticTexts["reading-headword"].firstMatch.waitForExistence(timeout: 15))
        capture("04-explore-reading")
        let count = app.staticTexts["reading-page-count"]
        XCTAssertTrue(count.waitForExistence(timeout: 5))
        XCTAssertTrue(count.label.hasPrefix("1 /"))
        let next = app.buttons["Next"]
        XCTAssertTrue(next.isEnabled)
        next.tap()
        XCTAssertTrue(count.label.hasPrefix("2 /"))
        app.buttons["Previous"].tap()
        XCTAssertTrue(count.label.hasPrefix("1 /"))
        app.buttons["Search preferences"].tap()
        XCTAssertTrue(app.sliders["Uniqueness"].waitForExistence(timeout: 5))
        capture("07-search-preferences")
        app.buttons["Cancel"].tap()
        app.buttons["List view"].tap()
        XCTAssertTrue(app.buttons["Reading view"].waitForExistence(timeout: 5))
        capture("08-explore-list")

        app.tabBars.buttons["Settings"].tap()
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        capture("05-settings")
    }

    /// Run only in the private, generated-asset simulator preflight.
    /// A missing or malformed model must fail this test rather than silently
    /// passing through the normal lexical fallback.
    func test_semanticPhraseSearch() throws {
        app.launchArguments += ["-UITestResetOnboarding", "-UITestSkipOnboarding"]
        app.launch()
        let explore = app.tabBars.buttons["Explore"]
        XCTAssertTrue(explore.waitForExistence(timeout: 10))
        explore.tap()
        let field = app.searchFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText("a quiet sadness about the past")
        let search = app.buttons["Explore this meaning"]
        scrollToElement(search, in: app, maxSwipes: 3)
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        let method = app.staticTexts["explore-retrieval-method"]
        XCTAssertTrue(method.waitForExistence(timeout: 10))
        let hybrid = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Semantic + definition matches · preview"), object: method)
        XCTAssertEqual(XCTWaiter.wait(for: [hybrid], timeout: 60), .completed)
        let reading = app.buttons["Reading view"]
        XCTAssertTrue(reading.waitForExistence(timeout: 5))
        reading.tap()
        XCTAssertTrue(app.staticTexts["reading-headword"].firstMatch.waitForExistence(timeout: 15))
        capture("09-semantic-reading")
        app.buttons["Search preferences"].tap()
        XCTAssertTrue(app.sliders["Uniqueness"].waitForExistence(timeout: 5))
        app.sliders["Uniqueness"].adjust(toNormalizedSliderPosition: 0.9)
        app.buttons["Apply"].tap()
        XCTAssertEqual(XCTWaiter.wait(for: [
            XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", "Semantic + definition matches · preview"), object: method)
        ], timeout: 30), .completed)
        XCTAssertTrue(app.staticTexts["reading-headword"].firstMatch.waitForExistence(timeout: 10))
    }

    private func capture(_ name: String) {
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// Scroll a form until `element` is on screen (Settings About is below the fold).
    private func scrollToElement(_ element: XCUIElement, in app: XCUIApplication, maxSwipes: Int = 6) {
        for _ in 0..<maxSwipes where !element.isHittable {
            app.swipeUp()
        }
    }
}

