import XCTest

/// Opt-in cinematic UI recording flows for `scripts/marketing_produce.sh`.
/// Skipped automatically during normal CI (`LAPPULSE_RECORD_MARKETING != "1"`).
final class MarketingRecordingUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    func testRecordLapFix1950() throws {
        try XCTSkipUnless(
            ProcessInfo.processInfo.environment["LAPPULSE_RECORD_MARKETING"] == "1",
            "Marketing UI recording only runs when invoked via scripts/marketing_produce.sh"
        )

        let app = XCUIApplication()
        let localeTag = ProcessInfo.processInfo.environment["LAPPULSE_RECORD_LOCALE"] ?? "en-US"
        let lang = localeTag.lowercased().hasPrefix("zh") ? "zh-Hans" : String(localeTag.prefix(2))
        app.launchArguments = [
            "-AppleLanguages", "(\(lang))",
            "-AppleLocale", localeTag.replacingOccurrences(of: "-", with: "_"),
            "-LapPulseMarketingScenario", "lapfix_1950"
        ]
        app.launch()

        // Beat 1: Show Pool Hub briefly so weekly total is established, then switch to Swims Log
        let logTab = app.buttons["tabButton_1"]
        XCTAssertTrue(logTab.waitForExistence(timeout: 8), "Swims Log tab must appear")
        if let readyFile = ProcessInfo.processInfo.environment["LAPPULSE_RECORD_READY_FILE"], !readyFile.isEmpty {
            try? "ready\n".write(toFile: readyFile, atomically: true, encoding: .utf8)
        }
        Thread.sleep(forTimeInterval: 1.3)
        logTab.tap()

        // Beat 2: Open today's 1,950 m swim
        let firstRow = app.buttons["swimRow_0"]
        XCTAssertTrue(firstRow.waitForExistence(timeout: 6), "1,950 m swim row must appear")
        Thread.sleep(forTimeInterval: 0.7)
        firstRow.tap()

        let distLabel = app.staticTexts["swimDetailDistanceLabel"]
        XCTAssertTrue(distLabel.waitForExistence(timeout: 5), "Detail distance label must appear")
        XCTAssertEqual(distLabel.label, "1,950 m")
        Thread.sleep(forTimeInterval: 1.1)

        // Beat 3: Open Lap Fixer -> tap +1 Length twice (truthful 1 length per tap!) -> Save
        let fixBtn = app.buttons["swimDetailFixButton"]
        XCTAssertTrue(fixBtn.waitForExistence(timeout: 4))
        fixBtn.tap()

        let addLapBtn = app.buttons["lapFixerAddLapButton"]
        XCTAssertTrue(addLapBtn.waitForExistence(timeout: 5), "+1 Length button must appear")
        Thread.sleep(forTimeInterval: 0.7)
        addLapBtn.tap()
        Thread.sleep(forTimeInterval: 0.85)
        addLapBtn.tap()
        Thread.sleep(forTimeInterval: 0.75)

        let saveBtn = app.buttons["lapFixerSaveButton"]
        XCTAssertTrue(saveBtn.waitForExistence(timeout: 4))
        saveBtn.tap()

        // Beat 4: Hold on live-updated 2,000 m detail screen
        let updatedPredicate = NSPredicate(format: "label == '2,000 m'")
        let expectUpdated = expectation(for: updatedPredicate, evaluatedWith: distLabel)
        wait(for: [expectUpdated], timeout: 5)
        Thread.sleep(forTimeInterval: 1.6)

        // Beat 5: Dismiss back and show updated Pool Hub weekly total
        let closeBtn = app.buttons["swimDetailCloseButton"]
        if closeBtn.waitForExistence(timeout: 3) {
            closeBtn.tap()
        }
        Thread.sleep(forTimeInterval: 0.5)
        let hubTab = app.buttons["tabButton_0"]
        if hubTab.waitForExistence(timeout: 4) {
            hubTab.tap()
        }
        Thread.sleep(forTimeInterval: 1.6)
    }
}
