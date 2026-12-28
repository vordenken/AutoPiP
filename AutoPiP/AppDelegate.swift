//
//  AppDelegate.swift
//  AutoPiP
//
//  Created by vordenken on 18.11.24.
//

import Cocoa
import SafariServices

@main
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {

    private static let extensionStateArgument = "--report-safari-extension-state"
    
    private(set) lazy var updateController = UpdateController()
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        if ProcessInfo.processInfo.arguments.contains(Self.extensionStateArgument) {
            reportSafariExtensionState()
            return
        }
        // Start Sparkle only for a normal host launch.
        _ = updateController
        setupMenu()
    }

    private func reportSafariExtensionState() {
        NSApp.setActivationPolicy(.prohibited)
        NSApp.windows.forEach { $0.orderOut(nil) }

        Task {
            let output: String
            do {
                let state = try await SFSafariExtensionManager.stateOfSafariExtension(withIdentifier: extensionBundleIdentifier)
                output = "AUTOPIP_EXTENSION_ENABLED=\(state.isEnabled)\n"
            } catch {
                output = "AUTOPIP_EXTENSION_ERROR=\(error.localizedDescription)\n"
            }
            FileHandle.standardOutput.write(Data(output.utf8))
            NSApp.terminate(nil)
        }
    }
    
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        return true
    }
    
    @objc func checkForUpdates(_ sender: Any?) {
        updateController.checkForUpdates()
    }
    
    private func setupMenu() {
        let mainMenu = NSMenu()
        // App Menu
        let appMenu = NSMenu()
        let appMenuItem = NSMenuItem(title: "AutoPiP", action: nil, keyEquivalent: "")
        appMenuItem.submenu = appMenu
        
        appMenu.addItem(NSMenuItem(title: "About AutoPiP", action: #selector(NSApplication.orderFrontStandardAboutPanel(_:)), keyEquivalent: ""))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "Check for updates...", action: #selector(checkForUpdates(_:)), keyEquivalent: ""))
        appMenu.addItem(NSMenuItem.separator())
        appMenu.addItem(NSMenuItem(title: "Close AutoPiP", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        
        // Support menu
        let supportMenu = NSMenu(title: "Support")
        let supportMenuItem = NSMenuItem(title: "Support", action: nil, keyEquivalent: "")
        supportMenuItem.submenu = supportMenu
        
        supportMenu.addItem(NSMenuItem(title: "GitHub Repository", action: #selector(openGitHub(_:)), keyEquivalent: ""))
        
        mainMenu.addItem(appMenuItem)
        mainMenu.addItem(supportMenuItem)
        
        NSApplication.shared.mainMenu = mainMenu
    }
    
    @objc func openGitHub(_ sender: Any?) {
        if let url = URL(string: "https://github.com/vordenken/AutoPiP") {
            NSWorkspace.shared.open(url)
        }
    }
}
