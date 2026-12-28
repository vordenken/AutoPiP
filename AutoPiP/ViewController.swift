//
//  ViewController.swift
//  AutoPiP
//
//  Created by vordenken on 18.11.24.
//

import Cocoa
import SafariServices
import WebKit
import os

let extensionBundleIdentifier = "com.vd.AutoPiP.Extension"

@MainActor
final class ViewController: NSViewController, WKNavigationDelegate, WKScriptMessageHandler {

    private static let logger = Logger(subsystem: "com.vd.AutoPiP", category: "HostUI")
    private var stateTask: Task<Void, Never>?
    private var safariTask: Task<Void, Never>?

    @IBOutlet var webView: WKWebView!

    override func viewDidLoad() {
        super.viewDidLoad()

        self.webView.navigationDelegate = self

        self.webView.configuration.userContentController.add(WeakScriptMessageHandler(delegate: self), name: "controller")

        self.webView.loadFileURL(Bundle.main.url(forResource: "Main", withExtension: "html")!, allowingReadAccessTo: Bundle.main.resourceURL!)
    }

    deinit {
        stateTask?.cancel()
        safariTask?.cancel()
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        if let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String {
            webView.callAsyncJavaScript("setVersion(version)", arguments: ["version": version], in: nil, in: .page) { result in
                if case let .failure(error) = result {
                    Self.logger.error("Could not display the app version: \(error.localizedDescription)")
                }
            }
        }

        let onboardingDone = UserDefaults.standard.bool(forKey: "OnboardingCompleted")

        if !onboardingDone {
            runJavaScript("startOnboarding()", operation: "start onboarding")
            return
        }

        showMainView()
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        handleNavigationError(error)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        handleNavigationError(error)
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        Self.logger.error("The host web content process terminated")
        showError(title: "Unable to Display AutoPiP", message: "Close and reopen AutoPiP to reload its interface.")
    }

    private func handleNavigationError(_ error: any Error) {
        // Cancelling a previous navigation is expected when a new page starts loading.
        guard (error as NSError).code != NSURLErrorCancelled || (error as NSError).domain != NSURLErrorDomain else { return }
        Self.logger.error("Could not load the host interface: \(error.localizedDescription)")
        showError(title: "Unable to Load AutoPiP", message: "Close and reopen AutoPiP to try again.")
    }

    private func runJavaScript(_ script: String, operation: String) {
        webView.evaluateJavaScript(script) { _, error in
            if let error {
                Self.logger.error("Could not \(operation, privacy: .public): \(error.localizedDescription)")
            }
        }
    }

    private func showMainView() {
        stateTask?.cancel()
        stateTask = Task { [weak self] in
            do {
                let state = try await SFSafariExtensionManager.stateOfSafariExtension(withIdentifier: extensionBundleIdentifier)
                guard !Task.isCancelled else { return }
                self?.runJavaScript("show(\(state.isEnabled), true)", operation: "display the extension state")
            } catch {
                guard !Task.isCancelled else { return }
                Self.logger.error("Could not read the Safari extension state: \(error.localizedDescription)")
                self?.runJavaScript("show(null, true)", operation: "display the unknown extension state")
            }
        }

        if let appDelegate = NSApp.delegate as? AppDelegate {
            let uc = appDelegate.updateController
            let json = """
            {autoCheck:\(uc.automaticallyChecksForUpdates),autoDownload:\(uc.automaticallyDownloadsUpdates),beta:\(uc.isBetaUpdatesEnabled)}
            """
            runJavaScript("setUpdateSettings(\(json))", operation: "display update settings")
        }
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard let body = message.body as? String, let command = HostMessage(body: body) else {
            Self.logger.error("Ignored an invalid host message")
            return
        }

        let uc = (NSApp.delegate as? AppDelegate)?.updateController
        switch command {
        case .openPreferences:
            openSafariAndQuit()
        case .openURL(let url):
            if !NSWorkspace.shared.open(url) {
                Self.logger.error("Could not open a support link")
            }
        case .onboardingDone(let settings):
            handleOnboardingDone(settings)
        case .checkForUpdates:
            uc?.checkForUpdates()
        case .setAutoCheck(let enabled):
            uc?.automaticallyChecksForUpdates = enabled
        case .setAutoDownload(let enabled):
            uc?.automaticallyDownloadsUpdates = enabled
        case .setBeta(let enabled):
            uc?.isBetaUpdatesEnabled = enabled
        }
    }

    private func handleOnboardingDone(_ settings: OnboardingSettings) {
        guard let uc = (NSApp.delegate as? AppDelegate)?.updateController else { return }

        if let autoCheck = settings.autoCheck {
            uc.automaticallyChecksForUpdates = autoCheck
        }
        if let autoDownload = settings.autoDownload {
            uc.automaticallyDownloadsUpdates = autoDownload
        }
        if let beta = settings.beta {
            uc.isBetaUpdatesEnabled = beta
        }

        UserDefaults.standard.set(true, forKey: "OnboardingCompleted")
        openSafariAndQuit()
    }

    private func openSafariAndQuit() {
        guard safariTask == nil else { return }
        safariTask = Task { [weak self] in
            defer { self?.safariTask = nil }
            do {
                try await SafariLauncher().openPreferencesOrSafari()
                guard !Task.isCancelled, self != nil else { return }
                NSApplication.shared.terminate(nil)
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                Self.logger.error("Could not open Safari: \(error.localizedDescription)")
                self?.showError(title: "Safari Could Not Be Opened", message: "Try again, or open Safari and enable AutoPiP in Settings > Extensions.")
            }
        }
    }

    private func showError(title: String, message: String) {
        guard let window = view.window else { return }
        let alert = NSAlert()
        alert.messageText = title
        alert.informativeText = message
        alert.addButton(withTitle: "OK")
        alert.beginSheetModal(for: window)
    }

}
