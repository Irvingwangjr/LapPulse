import XCTest

/// Full-Coverage End-to-End Interactive UX Flow Tests for LapPulse (100% TEST_PLAN.md Coverage).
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

    // MARK: - Flow 1.1: Complete 6-Step Swimmer Onboarding -> Pool Hub

    func testOnboardingCompleteFlowReachesPoolHub() {
        let app = launchApp(screen: "splash")

        let startBtn = app.buttons["onboardingStartButton"]
        XCTAssertTrue(startBtn.waitForExistence(timeout: 6), "Splash CTA must appear")
        startBtn.tap()

        for stepNum in 1...4 {
            let contBtn = app.buttons["onboardingContinueButton"]
            XCTAssertTrue(contBtn.waitForExistence(timeout: 8), "Continue button missing on step \(stepNum)")
            contBtn.tap()
        }

        let tryDemoBtn = app.buttons["onboardingTryDemoButton"]
        XCTAssertTrue(tryDemoBtn.waitForExistence(timeout: 18), "Blueprint Try Demo CTA must appear after calibration")
        tryDemoBtn.tap()

        XCTAssertTrue(app.buttons["hubAddSwimButton"].waitForExistence(timeout: 5), "Pool Hub should load after onboarding")
        XCTAssertTrue(app.buttons["tabButton_1"].exists, "Floating Tab Bar should be visible on Pool Hub")
    }

    // MARK: - Flow 1.2: Mid-Onboarding Skip Directly Reaches Pool Hub

    func testOnboardingSkipDirectToHubFlow() {
        let app = launchApp(screen: "splash")

        let skipBtn = app.buttons["onboardingSkipButton"]
        XCTAssertTrue(skipBtn.waitForExistence(timeout: 6), "Skip button must appear on splash")
        skipBtn.tap()

        XCTAssertTrue(app.buttons["hubAddSwimButton"].waitForExistence(timeout: 5), "Skipping onboarding must land directly on Pool Hub")
    }

    // MARK: - Flow 2.1: Empty State (Zero Sessions, Demo Off) -> Explore Demo Restores Hub

    func testEmptyStateAndDemoRestoreFlow() {
        let app = launchApp(screen: "empty")

        let tryDemo = app.buttons["emptyTryDemoButton"]
        XCTAssertTrue(tryDemo.waitForExistence(timeout: 6), "Empty state card must render when 0 swims & demo off")
        tryDemo.tap()

        XCTAssertTrue(app.buttons["hubSwolfButton"].waitForExistence(timeout: 5), "Tapping Try Demo must restore full Pool Hub with metrics")
    }

    // MARK: - Flow 2.3: HabitKit Check-In Grid (52-Week Sheet & 4:5 Share Wall Sheet)

    func testHabitGridFullYearAndShareWallFlow() {
        let app = launchApp(screen: "hub")

        let fullYearBtn = app.buttons["habitFullYearButton"]
        XCTAssertTrue(fullYearBtn.waitForExistence(timeout: 6), "Full-year habit grid trigger must exist")
        fullYearBtn.tap()

        let fullYearDone = app.buttons["fullYearDoneButton"]
        XCTAssertTrue(fullYearDone.waitForExistence(timeout: 4), "52-week full year sheet must open")
        fullYearDone.tap()

        let shareWallBtn = app.buttons["habitShareWallButton"]
        XCTAssertTrue(shareWallBtn.waitForExistence(timeout: 4), "Habit grid share wall trigger must exist")
        shareWallBtn.tap()

        let wallDone = app.buttons["habitWallDoneButton"]
        XCTAssertTrue(wallDone.waitForExistence(timeout: 4), "Annual swim wall share sheet must open")
        wallDone.tap()

        XCTAssertTrue(app.buttons["hubAddSwimButton"].waitForExistence(timeout: 4), "Must cleanly return to Hub")
    }

    // MARK: - Flow 2.5, 2.6, 6.3: Hub SWOLF Guide + Latest Swim Stacked Sheet + Share Poster + Swipe-Down

    func testHubLatestSwimShareCardAndSwipeDownDismissal() {
        let app = launchApp(screen: "hub")

        let swolfBtn = app.buttons["hubSwolfButton"]
        XCTAssertTrue(swolfBtn.waitForExistence(timeout: 6), "SWOLF explainer button must exist on Hub")
        swolfBtn.tap()

        let swolfDone = app.buttons["swolfDoneButton"]
        XCTAssertTrue(swolfDone.waitForExistence(timeout: 4), "SwolfExplainerSheet must open")
        swolfDone.tap()

        let latestCard = app.buttons["hubLatestSwimCard"]
        if !latestCard.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(latestCard.waitForExistence(timeout: 5), "Latest Swim debrief card must exist")
        latestCard.tap()

        let shareBtn = app.buttons["swimDetailShareButton"]
        XCTAssertTrue(shareBtn.waitForExistence(timeout: 5), "Detail sheet share button must appear")
        shareBtn.tap()

        let shareDone = app.buttons["shareCardDoneButton"]
        XCTAssertTrue(shareDone.waitForExistence(timeout: 5), "SwimShareCardSheet must open")
        shareDone.tap()

        let closeBtn = app.buttons["swimDetailCloseButton"]
        XCTAssertTrue(closeBtn.waitForExistence(timeout: 4))
        let topDragStart = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.14))
        let dragEnd = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        topDragStart.press(forDuration: 0.05, thenDragTo: dragEnd)

        XCTAssertTrue(app.buttons["hubAddSwimButton"].waitForExistence(timeout: 5), "Swipe-down gesture must dismiss stacked detail sheet back to Hub")
    }

    // MARK: - Flow 3.1, 3.2, 5.3, 6.4: Stroke Filter Empty State + Free 6th-Row Paywall + Trends Paywall & Restore

    func testStrokeFilterPaywallLockAndTrendsPaywallFlow() {
        let app = launchApp(screen: "log")

        // 1. Filter to Butterfly (0 demo butterfly sessions -> clean empty filter card)
        let butterflyChip = app.buttons["strokeFilter_butterfly"]
        XCTAssertTrue(butterflyChip.waitForExistence(timeout: 6), "Butterfly filter chip must exist")
        butterflyChip.tap()
        XCTAssertTrue(app.otherElements["logEmptyFilterView"].waitForExistence(timeout: 4) || app.staticTexts["logEmptyFilterView"].waitForExistence(timeout: 4), "Empty stroke filter state must render")

        // 2. Restore All filter -> tap 6th session: OPEN HISTORY shows free hero telemetry + calories,
        //    while deep analysis card offers `proDeepAnalysisUnlockButton` -> Paywall opens!
        app.buttons["strokeFilter_all"].tap()
        let olderRow = app.buttons["swimRow_5"]
        if !olderRow.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(olderRow.waitForExistence(timeout: 5), "6th swim row should exist")
        olderRow.tap()

        let detailClose = app.buttons["swimDetailCloseButton"]
        XCTAssertTrue(detailClose.waitForExistence(timeout: 5), "Tapping 6th historical swim must open SwimDetailView (never hard-block history)")
        XCTAssertTrue(app.staticTexts["swimDetailDistanceLabel"].waitForExistence(timeout: 3), "Free hero distance must render on older swims")
        XCTAssertTrue(
            app.otherElements["swimDetailCaloriesPill"].waitForExistence(timeout: 3)
                || app.staticTexts["swimDetailCaloriesPill"].waitForExistence(timeout: 3),
            "Active calories pill must render on SwimDetailView"
        )

        let unlockDeepBtn = app.buttons["proDeepAnalysisUnlockButton"]
        if !unlockDeepBtn.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(unlockDeepBtn.waitForExistence(timeout: 5), "Older swim must present Pro Deep Analysis unlock CTA for Free users")
        unlockDeepBtn.tap()

        let paywallCancel = app.buttons["paywallCancelButton"]
        XCTAssertTrue(paywallCancel.waitForExistence(timeout: 5), "Tapping Deep Analysis unlock CTA must open PaywallView")

        // Sticky bottom CTA & Restore Purchases must be immediately visible above the fold WITHOUT scrolling!
        let purchaseBtn = app.buttons["paywallPurchaseButton"]
        XCTAssertTrue(purchaseBtn.waitForExistence(timeout: 3), "Paywall primary CTA must exist immediately")
        XCTAssertTrue(purchaseBtn.isHittable, "Paywall primary CTA must be pinned above the fold without scrolling")

        let restoreBtn = app.buttons["paywallRestoreButton"]
        XCTAssertTrue(restoreBtn.exists && restoreBtn.isHittable, "Restore Purchases must be pinned above the fold without scrolling")
        restoreBtn.tap()
        paywallCancel.tap()

        XCTAssertTrue(detailClose.waitForExistence(timeout: 5), "Dismissing Paywall returns to SwimDetailView")
        detailClose.tap()

        // 3. Switch to Records & CSS tab -> tap Pro SWOLF Trend CTA -> Paywall opens
        let recordsTab = app.buttons["tabButton_2"]
        XCTAssertTrue(recordsTab.waitForExistence(timeout: 4))
        recordsTab.tap()

        let unlockTrends = app.buttons["trendsUnlockProButton"]
        if !unlockTrends.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(unlockTrends.waitForExistence(timeout: 5), "Trends Pro unlock button must appear for Free user")
        unlockTrends.tap()
        XCTAssertTrue(paywallCancel.waitForExistence(timeout: 5), "Tapping Trends CTA must present PaywallView")
        paywallCancel.tap()
    }

    // MARK: - Flow 3.3, 4.3, 4.4: Stacked Detail Sheet -> LapFixer Add +1 Lap Save (Live Refresh!) -> Reset Original -> Close

    func testSwimLogStackedSheetLapFixerLiveRefreshAndResetFlow() {
        let app = launchApp(screen: "log")

        let firstRow = app.buttons["swimRow_0"]
        XCTAssertTrue(firstRow.waitForExistence(timeout: 6), "First swim log row must appear")
        firstRow.tap()

        let closeBtn = app.buttons["swimDetailCloseButton"]
        XCTAssertTrue(closeBtn.waitForExistence(timeout: 5), "SwimDetailView stacked sheet must show close button")
        XCTAssertFalse(app.buttons["tabButton_1"].isHittable, "Floating Tab Bar must be cleanly covered beneath detail sheet")

        let distLabel = app.staticTexts["swimDetailDistanceLabel"]
        XCTAssertTrue(distLabel.waitForExistence(timeout: 3))
        XCTAssertEqual(distLabel.label, "1,500 m")

        // Open LapFixer -> Add +1 Missed Lap (+25 m) -> Save -> Detail sheet updates LIVE to 1,525 m!
        app.buttons["swimDetailFixButton"].tap()
        let addLapBtn = app.buttons["lapFixerAddLapButton"]
        XCTAssertTrue(addLapBtn.waitForExistence(timeout: 4), "Add missed lap button must exist")
        addLapBtn.tap()
        app.buttons["lapFixerSaveButton"].tap()

        let updatedPredicate = NSPredicate(format: "label == '1,525 m'")
        let expectUpdated = expectation(for: updatedPredicate, evaluatedWith: distLabel)
        wait(for: [expectUpdated], timeout: 5)

        // Re-open LapFixer -> scroll to Reset to Original Apple Health Data -> Detail sheet reverts LIVE to 1,500 m!
        app.buttons["swimDetailFixButton"].tap()
        let resetBtn = app.buttons["lapFixerResetButton"]
        for _ in 0..<8 where !resetBtn.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(resetBtn.waitForExistence(timeout: 4), "Reset original button must appear for edited workout")
        resetBtn.tap()

        let revertedPredicate = NSPredicate(format: "label == '1,500 m'")
        let expectReverted = expectation(for: revertedPredicate, evaluatedWith: distLabel)
        wait(for: [expectReverted], timeout: 5)

        closeBtn.tap()
        XCTAssertTrue(firstRow.waitForExistence(timeout: 4), "Dismissing detail sheet must reveal Swim Log list")
        XCTAssertTrue(app.buttons["tabButton_1"].isHittable, "Floating Tab Bar must be interactive again")
    }

    // MARK: - Flow 2.2, 3.4, 4.2: Manual Multi-Stroke Creation -> Demo Banner Hides -> Swipe-to-Delete

    func testManualMultiStrokeCreationDemoHideAndSwipeDeleteFlow() {
        let app = launchApp(screen: "hub")

        let addBtn = app.buttons["hubAddSwimButton"]
        XCTAssertTrue(addBtn.waitForExistence(timeout: 6), "Hub '+' button must exist")
        addBtn.tap()

        let imPreset = app.buttons["manualPreset_im400"]
        XCTAssertTrue(imPreset.waitForExistence(timeout: 5), "4x100 IM multi-stroke preset chip must exist")
        imPreset.tap()

        let saveBtn = app.buttons["manualSaveButton"]
        XCTAssertTrue(saveBtn.isEnabled)
        saveBtn.tap()

        // Demo banner must disappear once a real manual workout is logged (useDemoData auto-turns OFF)!
        let logTab = app.buttons["tabButton_1"]
        XCTAssertTrue(logTab.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["hubDemoBanner"].exists, "Demo banner must hide once user has a real workout")
        logTab.tap()

        let manualRow = app.buttons["swimRow_0"]
        XCTAssertTrue(manualRow.waitForExistence(timeout: 4), "Saved manual workout must appear at top of Swims list")
        XCTAssertFalse(app.buttons["swimRow_1"].exists, "Saving a manual workout must turn off demo mode cleanly so only real swims show")

        // Explicitly toggling Demo Mode ON in Settings must work EVEN when a real manual workout exists!
        let settingsTab = app.buttons["tabButton_3"]
        settingsTab.tap()
        let demoToggle = app.switches["settingsDemoModeToggle"]
        for _ in 0..<3 where !demoToggle.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(demoToggle.waitForExistence(timeout: 5), "Demo Mode switch must exist in Settings")
        let toggleThumb = demoToggle.switches.firstMatch.exists ? demoToggle.switches.firstMatch : demoToggle
        toggleThumb.tap()

        logTab.tap()
        XCTAssertTrue(app.buttons["swimRow_1"].waitForExistence(timeout: 5), "Enabling Demo Mode in Settings must overlay sample swims even with manual workouts present")

        // Turn Demo Mode back OFF -> delete the manual workout from stacked detail sheet
        settingsTab.tap()
        for _ in 0..<3 where !demoToggle.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(demoToggle.waitForExistence(timeout: 4))
        toggleThumb.tap()
        logTab.tap()

        XCTAssertTrue(manualRow.waitForExistence(timeout: 4))
        manualRow.tap()
        let deleteBtn = app.buttons["swimDetailDeleteButton"]
        XCTAssertTrue(deleteBtn.waitForExistence(timeout: 5), "Manual workout detail sheet must expose delete action")
        deleteBtn.tap()

        // After deleting the only manual workout with Demo Mode OFF, list cleanly renders empty state
        XCTAssertTrue(
            app.otherElements["logEmptyFilterView"].waitForExistence(timeout: 5)
                || app.staticTexts["logEmptyFilterView"].waitForExistence(timeout: 5),
            "Deleting last real swim with Demo Mode OFF must cleanly show empty state"
        )
    }

    // MARK: - Flow 6.1, 6.2: Settings Unit Switch (Metric <-> Imperial) + Goal Steppers

    func testSettingsUnitSwitchAndGoalSteppersFlow() {
        let app = launchApp(screen: "settings")

        let imperialBtn = app.buttons["unitOption_imperial"]
        if !imperialBtn.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(imperialBtn.waitForExistence(timeout: 6), "Imperial unit segment button must exist")
        imperialBtn.tap()

        let ydPredicate = NSPredicate(format: "label CONTAINS 'yd'")
        XCTAssertTrue(app.staticTexts.matching(ydPredicate).firstMatch.waitForExistence(timeout: 4))

        let metricBtn = app.buttons["unitOption_metric"]
        metricBtn.tap()
        let mPredicate = NSPredicate(format: "label CONTAINS ' m'")
        XCTAssertTrue(app.staticTexts.matching(mPredicate).firstMatch.waitForExistence(timeout: 4))

        // Verify Weekly & Monthly Goal steppers mutate displayed values cleanly
        let weeklyVal = app.staticTexts["weeklyGoalValue"]
        let beforeWeekly = weeklyVal.label
        app.buttons["weeklyGoalIncrement"].tap()
        XCTAssertNotEqual(weeklyVal.label, beforeWeekly, "Weekly goal stepper '+' must increment goal")
        app.buttons["weeklyGoalDecrement"].tap()
        XCTAssertEqual(weeklyVal.label, beforeWeekly, "Weekly goal stepper '-' must restore previous goal")

        let monthlyVal = app.staticTexts["monthlyGoalValue"]
        let beforeMonthly = monthlyVal.label
        app.buttons["monthlyGoalIncrement"].tap()
        XCTAssertNotEqual(monthlyVal.label, beforeMonthly, "Monthly goal stepper '+' must increment goal")
        app.buttons["monthlyGoalDecrement"].tap()
        XCTAssertEqual(monthlyVal.label, beforeMonthly, "Monthly goal stepper '-' must restore previous goal")
    }
}
