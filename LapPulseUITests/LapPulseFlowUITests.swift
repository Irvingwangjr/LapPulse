import XCTest

/// End-to-End Interactive UX Flow Tests for LapPulse.
/// Verifies real user tap paths, stacked sheet navigation, gesture dismissal, multi-stroke logging & unit switching.
final class LapPulseFlowUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    private func launchApp(screen: String, extraArgs: [String] = []) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(zh-Hans)", "-qaResetState", "-qaScreen", screen] + extraArgs
        app.launch()
        return app
    }

    // MARK: - Flow 1: Complete 6-Step Swimmer Onboarding -> Pool Hub

    func testOnboardingCompleteFlowReachesPoolHub() {
        let app = launchApp(screen: "splash")

        let startBtn = app.buttons["onboardingStartButton"]
        XCTAssertTrue(startBtn.waitForExistence(timeout: 6), "Splash CTA must appear")
        startBtn.tap()

        // Step 1 (Device) -> Step 2 (Goal) -> Step 3 (Pool/Stroke) -> Step 4 (Level/Ruler) -> Step 5 (Blueprint)
        for stepNum in 1...4 {
            let contBtn = app.buttons["onboardingContinueButton"]
            XCTAssertTrue(contBtn.waitForExistence(timeout: 4), "Continue button missing on onboarding step \(stepNum)")
            contBtn.tap()
        }

        // Wait for Cal AI calibration animation to reveal blueprint & demo CTA
        let tryDemoBtn = app.buttons["onboardingTryDemoButton"]
        XCTAssertTrue(tryDemoBtn.waitForExistence(timeout: 8), "Blueprint Try Demo CTA must appear after calibration")
        tryDemoBtn.tap()

        // Verify Pool Hub loaded with Floating Tab Bar & Add button
        XCTAssertTrue(app.buttons["hubAddSwimButton"].waitForExistence(timeout: 5), "Pool Hub should load after onboarding")
        XCTAssertTrue(app.buttons["tabButton_1"].exists, "Floating Tab Bar should be visible on Pool Hub")
    }

    // MARK: - Flow 2: Swim Log -> Stacked Sheet Detail -> Lap Fixer -> Dismiss Back to Log

    func testSwimLogStackedSheetAndLapFixerReturnFlow() {
        let app = launchApp(screen: "log")

        let firstRow = app.buttons["swimRow_0"]
        XCTAssertTrue(firstRow.waitForExistence(timeout: 6), "First swim log row must appear")
        firstRow.tap()

        // Stacked sheet opens with clear top-left close button (✕) and covers underlying tab bar
        let closeBtn = app.buttons["swimDetailCloseButton"]
        XCTAssertTrue(closeBtn.waitForExistence(timeout: 5), "SwimDetailView stacked sheet must show close button")
        XCTAssertFalse(app.buttons["tabButton_1"].isHittable, "Floating Tab Bar must be cleanly covered beneath detail sheet")

        // Open Lap Fixer stacked on top of Detail Sheet -> Cancel cleanly back to Detail
        let fixBtn = app.buttons["swimDetailFixButton"]
        XCTAssertTrue(fixBtn.waitForExistence(timeout: 3), "Lap Fixer toolbar button must exist")
        fixBtn.tap()

        let fixerCancel = app.buttons["lapFixerCancelButton"]
        XCTAssertTrue(fixerCancel.waitForExistence(timeout: 4), "LapFixerSheet must open")
        XCTAssertTrue(app.buttons["lapFixerSaveButton"].exists, "LapFixerSheet save button must exist")
        fixerCancel.tap()

        // Close Detail stacked sheet -> cleanly back on Swim Log list
        XCTAssertTrue(closeBtn.waitForExistence(timeout: 4), "Detail sheet should still be active after closing LapFixer")
        closeBtn.tap()

        XCTAssertTrue(firstRow.waitForExistence(timeout: 4), "Dismissing detail sheet must cleanly reveal Swim Log list")
        XCTAssertTrue(app.buttons["tabButton_1"].isHittable, "Floating Tab Bar must be interactive again after sheet dismissal")
    }

    // MARK: - Flow 3: Hub SWOLF Guide + Latest Swim Stacked Sheet + Share Poster + Swipe-Down Dismissal

    func testHubLatestSwimShareCardAndSwipeDownDismissal() {
        let app = launchApp(screen: "hub")

        // 1. Open & close SWOLF 3-second explainer sheet
        let swolfBtn = app.buttons["hubSwolfButton"]
        XCTAssertTrue(swolfBtn.waitForExistence(timeout: 6), "SWOLF explainer button must exist on Hub")
        swolfBtn.tap()

        let swolfDone = app.buttons["swolfDoneButton"]
        XCTAssertTrue(swolfDone.waitForExistence(timeout: 4), "SwolfExplainerSheet must open")
        swolfDone.tap()

        // 2. Scroll to Latest Swim card & open Stacked Sheet
        let latestCard = app.buttons["hubLatestSwimCard"]
        if !latestCard.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(latestCard.waitForExistence(timeout: 5), "Latest Swim debrief card must exist")
        latestCard.tap()

        // 3. Open 4:5 Gallery Share Poster & close cleanly
        let shareBtn = app.buttons["swimDetailShareButton"]
        XCTAssertTrue(shareBtn.waitForExistence(timeout: 5), "Detail sheet share button must appear")
        shareBtn.tap()

        let shareDone = app.buttons["shareCardDoneButton"]
        XCTAssertTrue(shareDone.waitForExistence(timeout: 5), "SwimShareCardSheet must open")
        shareDone.tap()

        // 4. Dismiss stacked detail sheet via natural downward swipe gesture from top header!
        let closeBtn = app.buttons["swimDetailCloseButton"]
        XCTAssertTrue(closeBtn.waitForExistence(timeout: 4))
        let topDragStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.14))
        let dragEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        topDragStart.press(forDuration: 0.05, thenDragTo: dragEnd)

        XCTAssertTrue(app.buttons["hubAddSwimButton"].waitForExistence(timeout: 5), "Swipe-down gesture must dismiss stacked detail sheet back to Hub")
    }

    // MARK: - Flow 4: Manual Multi-Stroke Workout Creation (4×100 IM Preset -> Save)

    func testManualMultiStrokeLogCreationFlow() {
        let app = launchApp(screen: "hub")

        let addBtn = app.buttons["hubAddSwimButton"]
        XCTAssertTrue(addBtn.waitForExistence(timeout: 6), "Hub '+' button must exist")
        addBtn.tap()

        let imPreset = app.buttons["manualPreset_im400"]
        XCTAssertTrue(imPreset.waitForExistence(timeout: 5), "4x100 IM multi-stroke preset chip must exist")
        imPreset.tap()

        let saveBtn = app.buttons["manualSaveButton"]
        XCTAssertTrue(saveBtn.isEnabled, "Save button must be enabled with valid workout")
        saveBtn.tap()

        // Sheet dismisses cleanly back to Hub -> Demo banner must disappear now that a real manual swim exists!
        let logTab = app.buttons["tabButton_1"]
        XCTAssertTrue(logTab.waitForExistence(timeout: 5), "Should return to Hub after saving manual workout")
        XCTAssertFalse(app.buttons["hubDemoBanner"].exists, "Demo banner must disappear once user saves a real workout")
        logTab.tap()

        XCTAssertTrue(app.buttons["swimRow_0"].waitForExistence(timeout: 4), "Saved manual workout should be visible in Swim Log")
    }

    // MARK: - Flow 5: Settings Unit Switch (Metric <-> Imperial) Without Layout Clipping

    func testSettingsUnitSwitchFlow() {
        let app = launchApp(screen: "settings")

        let imperialBtn = app.buttons["unitOption_imperial"]
        if !imperialBtn.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(imperialBtn.waitForExistence(timeout: 6), "Imperial unit segment button must exist")
        imperialBtn.tap()

        // Verify goals dynamically update to yards ('yd')
        let ydPredicate = NSPredicate(format: "label CONTAINS 'yd'")
        XCTAssertTrue(app.staticTexts.matching(ydPredicate).firstMatch.waitForExistence(timeout: 4), "Goal values must update to yards after switching to imperial")

        // Switch cleanly back to Metric
        let metricBtn = app.buttons["unitOption_metric"]
        XCTAssertTrue(metricBtn.exists)
        metricBtn.tap()

        let mPredicate = NSPredicate(format: "label CONTAINS ' m'")
        XCTAssertTrue(app.staticTexts.matching(mPredicate).firstMatch.waitForExistence(timeout: 4), "Goal values must switch back to meters")
    }
}
