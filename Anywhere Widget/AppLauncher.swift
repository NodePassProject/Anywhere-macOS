//
//  AppLauncher.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import AppKit
import AnywhereCore

enum AppLauncher {
    static func launchIfNeeded() {
        guard NSRunningApplication.runningApplications(withBundleIdentifier: AWCore.Identifier.bundle).isEmpty else { return }
        let appURL = Bundle.main.bundleURL
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
        guard appURL.pathExtension == "app" else { return }
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        configuration.addsToRecentItems = false
        NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
    }
}
