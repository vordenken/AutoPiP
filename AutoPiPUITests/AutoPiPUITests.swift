//
//  AutoPiPUITests.swift
//  AutoPiPUITests
//
//  Created by vordenken on 18.11.24.
//

import XCTest

final class AutoPiPUITests: XCTestCase {

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testOnboardingNavigation() {
        let app = launchApp(onboardingCompleted: false)
        XCTAssertTrue(app.staticTexts["Welcome to AutoPiP"].waitForExistence(timeout: 10))

        app.buttons["Continue"].click()
        XCTAssertTrue(app.staticTexts["Features"].waitForExistence(timeout: 5))

        app.buttons["Back"].click()
        XCTAssertTrue(app.staticTexts["Welcome to AutoPiP"].waitForExistence(timeout: 5))

        app.buttons["Continue"].click()
        XCTAssertTrue(app.staticTexts["Features"].waitForExistence(timeout: 5))
        app.buttons["Continue"].click()
        XCTAssertTrue(app.staticTexts["Updates"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.checkBoxes["Automatically check for updates"].exists)
        XCTAssertTrue(app.checkBoxes["Automatically download updates"].exists)
        XCTAssertTrue(app.checkBoxes["Include beta updates"].exists)
        XCTAssertTrue(app.buttons["Done – Open Safari"].exists)

        app.buttons["Back"].click()
        XCTAssertTrue(app.staticTexts["Features"].waitForExistence(timeout: 5))
    }

    @MainActor
    func testMainViewDisplaysUpdateSettings() {
        let app = launchApp(onboardingCompleted: true)
        XCTAssertTrue(app.buttons["Open Safari Settings…"].waitForExistence(timeout: 15))
        XCTAssertTrue(app.buttons["Check for Updates Now"].exists)
        XCTAssertTrue(app.checkBoxes["Automatically check for updates"].exists)
        XCTAssertTrue(app.checkBoxes["Include beta updates"].exists)
        let downloads = app.checkBoxes["Automatically download updates"]
        XCTAssertTrue(downloads.exists)
        XCTAssertFalse(downloads.isEnabled)
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "value BEGINSWITH 'v'")).firstMatch.exists)
    }

    @MainActor
    func testLaunchPerformance() {
        let app = configuredApp(onboardingCompleted: false)
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            app.launch()
        }
    }

    @MainActor
    private func configuredApp(onboardingCompleted: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        // Argument-domain defaults isolate the selected screen without overwriting saved preferences.
        app.launchArguments = [
            "-OnboardingCompleted", onboardingCompleted ? "YES" : "NO",
            "-SUEnableAutomaticChecks", "NO",
            "-SUAutomaticallyUpdate", "NO"
        ]
        return app
    }

    @MainActor
    private func launchApp(onboardingCompleted: Bool) -> XCUIApplication {
        let app = configuredApp(onboardingCompleted: onboardingCompleted)
        app.launch()
        return app
    }
}
