import Cocoa
import SafariServices
import os

@MainActor
struct SafariLauncher {
    private static let logger = Logger(subsystem: "com.vd.AutoPiP", category: "SafariLauncher")

    private let showPreferences: () async throws -> Void
    private let safariURL: () -> URL?
    private let openSafari: (URL) async throws -> Void

    init(
        showPreferences: @escaping () async throws -> Void = {
            try await SFSafariApplication.showPreferencesForExtension(withIdentifier: extensionBundleIdentifier)
        },
        safariURL: @escaping () -> URL? = {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.Safari")
        },
        openSafari: @escaping (URL) async throws -> Void = { url in
            _ = try await NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
        }
    ) {
        self.showPreferences = showPreferences
        self.safariURL = safariURL
        self.openSafari = openSafari
    }

    enum LaunchError: LocalizedError {
        case safariNotFound

        var errorDescription: String? {
            "Safari could not be found on this Mac."
        }
    }

    func openPreferencesOrSafari() async throws {
        try Task.checkCancellation()
        do {
            try await showPreferences()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            try Task.checkCancellation()
            Self.logger.error("Could not open Safari extension settings: \(error.localizedDescription)")
            guard let url = safariURL() else {
                throw LaunchError.safariNotFound
            }
            try await openSafari(url)
        }
        try Task.checkCancellation()
    }
}
