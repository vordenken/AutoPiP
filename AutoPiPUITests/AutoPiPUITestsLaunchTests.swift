//
//  AutoPiPUITestsLaunchTests.swift
//  AutoPiPUITests
//
//  Created by vordenken on 18.11.24.
//

import XCTest

final class AutoPiPUITestsLaunchTests: XCTestCase {

    override class var runsForEachTargetApplicationUIConfiguration: Bool {
        true
    }

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor
    func testLaunch() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-OnboardingCompleted", "NO", "-SUEnableAutomaticChecks", "NO", "-SUAutomaticallyUpdate", "NO"]
        app.launch()

        XCTAssertTrue(app.staticTexts["Welcome to AutoPiP"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["Continue"].exists)

        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "Launch Screen"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
