//
//  SoftwareUpdater.swift
//  Anywhere
//
//  Created by NodePassProject on 11/15/26.
//

import AppKit
import Combine
import Observation
import Sparkle
import AnywhereCore

nonisolated private let logger = AnywhereLogger(category: "SoftwareUpdater")

@MainActor
@Observable
final class SoftwareUpdater {
    let isConfigured: Bool
    private(set) var canCheckForUpdates = false

    var automaticallyChecksForUpdates: Bool {
        didSet { controller.updater.automaticallyChecksForUpdates = automaticallyChecksForUpdates }
    }

    @ObservationIgnored private let controller: SPUStandardUpdaterController
    @ObservationIgnored private let delegate: UpdaterDelegate
    @ObservationIgnored private var canCheckObservation: AnyCancellable?

    init() {
        let delegate = UpdaterDelegate()
        let controller = SPUStandardUpdaterController(startingUpdater: false, updaterDelegate: delegate, userDriverDelegate: nil)
        self.delegate = delegate
        self.controller = controller
        isConfigured = Self.infoValue("SUFeedURL") != nil && Self.infoValue("SUPublicEDKey") != nil
        automaticallyChecksForUpdates = controller.updater.automaticallyChecksForUpdates

        guard isConfigured else {
            logger.info(.update, "SUFeedURL or SUPublicEDKey is empty, updater not started")
            return
        }
        controller.startUpdater()
        canCheckObservation = controller.updater.publisher(for: \.canCheckForUpdates)
            .sink { [weak self] canCheck in self?.canCheckForUpdates = canCheck }
    }

    func checkForUpdates() {
        guard canCheckForUpdates else { return }
        NSApplication.shared.activate()
        controller.checkForUpdates(nil)
    }

    private static func infoValue(_ key: String) -> String? {
        let value = (Bundle.main.object(forInfoDictionaryKey: key) as? String)?.trimmingCharacters(in: .whitespaces)
        return value?.isEmpty == false ? value : nil
    }
}

private final class UpdaterDelegate: NSObject, SPUUpdaterDelegate {
    func updater(_ updater: SPUUpdater, mayPerform updateCheck: SPUUpdateCheck) throws {
        #if DEBUG
        if updateCheck == .updatesInBackground {
            throw NSError(domain: "com.argsment.Anywhere.SoftwareUpdater", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Debug builds check for updates only on request.",
            ])
        }
        #endif
    }
}
