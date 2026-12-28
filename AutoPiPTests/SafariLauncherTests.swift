import Foundation
import Testing
@testable import AutoPiP

@MainActor
struct SafariLauncherTests {
    private enum TestError: Error {
        case preferencesUnavailable
        case launchFailed
    }

    @Test func opensPreferencesWithoutLaunchingSafariAgain() async throws {
        var openedPreferences = false
        let launcher = SafariLauncher(
            showPreferences: { openedPreferences = true },
            safariURL: { Issue.record("Safari lookup must not run after opening preferences"); return nil },
            openSafari: { _ in Issue.record("Safari must not be launched again") }
        )

        try await launcher.openPreferencesOrSafari()
        #expect(openedPreferences)
    }

    @Test func waitsForFallbackLaunchToComplete() async throws {
        let url = URL(fileURLWithPath: "/Applications/Safari.app")
        var launchedSafari = false
        let launcher = SafariLauncher(
            showPreferences: { throw TestError.preferencesUnavailable },
            safariURL: { url },
            openSafari: { receivedURL in
                #expect(receivedURL == url)
                await Task.yield()
                launchedSafari = true
            }
        )

        try await launcher.openPreferencesOrSafari()
        #expect(launchedSafari)
    }

    @Test func reportsMissingSafariInsteadOfSucceeding() async {
        let launcher = SafariLauncher(
            showPreferences: { throw TestError.preferencesUnavailable },
            safariURL: { nil },
            openSafari: { _ in Issue.record("Cannot launch Safari without its URL") }
        )

        await #expect(throws: SafariLauncher.LaunchError.safariNotFound) {
            try await launcher.openPreferencesOrSafari()
        }
    }

    @Test func propagatesFailedFallbackLaunch() async {
        let launcher = SafariLauncher(
            showPreferences: { throw TestError.preferencesUnavailable },
            safariURL: { URL(fileURLWithPath: "/Applications/Safari.app") },
            openSafari: { _ in throw TestError.launchFailed }
        )

        await #expect(throws: TestError.launchFailed) {
            try await launcher.openPreferencesOrSafari()
        }
    }

    @Test func cancellationPreventsFallbackAndSuccessfulCompletion() async {
        var reachedPreferences = false
        let launcher = SafariLauncher(
            showPreferences: {
                reachedPreferences = true
                withUnsafeCurrentTask { $0?.cancel() }
                throw TestError.preferencesUnavailable
            },
            safariURL: { Issue.record("Cancelled work must not look up Safari"); return nil },
            openSafari: { _ in Issue.record("Cancelled work must not launch Safari") }
        )

        let task = Task {
            _ = await #expect(throws: CancellationError.self) {
                try await launcher.openPreferencesOrSafari()
            }
        }
        await task.value
        #expect(reachedPreferences)
    }
}
