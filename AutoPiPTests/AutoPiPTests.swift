//
//  AutoPiPTests.swift
//  AutoPiPTests
//
//  Created by vordenken on 18.11.24.
//

import Testing
import WebKit
@testable import AutoPiP

@MainActor
struct AutoPiPTests {

    @Test func parsesOnboardingSettings() throws {
        let settings = try #require(OnboardingSettings(
            jsonString: #"{"autoCheck":true,"autoDownload":false,"beta":true}"#
        ))

        #expect(settings.autoCheck == true)
        #expect(settings.autoDownload == false)
        #expect(settings.beta == true)
    }

    @Test func ignoresInvalidSettingTypesIndividually() throws {
        let settings = try #require(OnboardingSettings(
            jsonString: #"{"autoCheck":true,"autoDownload":"yes"}"#
        ))

        #expect(settings.autoCheck == true)
        #expect(settings.autoDownload == nil)
        #expect(settings.beta == nil)
    }

    @Test func rejectsMalformedOnboardingJSON() {
        #expect(OnboardingSettings(jsonString: "not-json") == nil)
    }

    @Test(arguments: ["0", "1", "2", "0.0", "1.0", "null", "\"true\"", "[]", "{}"])
    func ignoresNonBooleanSettings(value: String) throws {
        let settings = try #require(OnboardingSettings(
            jsonString: "{\"autoCheck\":\(value),\"autoDownload\":false,\"beta\":true}"
        ))

        #expect(settings.autoCheck == nil)
        #expect(settings.autoDownload == false)
        #expect(settings.beta == true)
    }

    @Test(arguments: ["[]", "null", "true", "1", "\"settings\""])
    func rejectsNonObjectOnboardingJSON(json: String) {
        #expect(OnboardingSettings(jsonString: json) == nil)
    }

    @Test(arguments: [
        ("open-preferences", HostMessage.openPreferences),
        ("check-for-updates", .checkForUpdates),
        ("set-auto-check:true", .setAutoCheck(true)),
        ("set-auto-check:false", .setAutoCheck(false)),
        ("set-auto-download:true", .setAutoDownload(true)),
        ("set-auto-download:false", .setAutoDownload(false)),
        ("set-beta:true", .setBeta(true)),
        ("set-beta:false", .setBeta(false))
    ])
    func parsesHostCommands(body: String, expected: HostMessage) {
        #expect(HostMessage(body: body) == expected)
    }

    @Test(arguments: ["set-auto-check", "set-auto-download", "set-beta"], ["", "1", "0", "TRUE", "invalidtrue", "false:true", "true "])
    func rejectsInvalidSettingCommands(command: String, value: String) {
        #expect(HostMessage(body: "\(command):\(value)") == nil)
    }

    @Test func preservesStructuredMessagePayloads() throws {
        let url = try #require(URL(string: "https://github.com/vordenken/AutoPiP?source=host:link"))
        #expect(HostMessage(body: "open-url:\(url.absoluteString)") == .openURL(url))
        let json = #"{"autoCheck":true,"autoDownload":false,"beta":false}"#
        let settings = try #require(OnboardingSettings(jsonString: json))
        #expect(HostMessage(body: "onboarding-done:\(json)") == .onboardingDone(settings))
        #expect(HostMessage(body: "onboarding-done:invalid") == nil)
        #expect(HostMessage(body: "unknown-command") == nil)
    }

    @Test func webViewDoesNotRetainItsControllerThroughTheMessageHandler() {
        let webView = WKWebView()
        weak var releasedController: ViewController?

        do {
            let controller = ViewController()
            controller.webView = webView
            controller.viewDidLoad()
            releasedController = controller
        }

        // Keep the web view alive to prove that its registered handler is weak.
        #expect(releasedController == nil)
        webView.stopLoading()
    }
}
