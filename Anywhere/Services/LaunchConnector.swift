//
//  LaunchConnector.swift
//  Anywhere
//
//  Created by NodePassProject on 11/30/26.
//

import Foundation
import NetworkExtension
import AnywhereCore
import AnywhereData

enum LaunchConnector {
    private static let defaultsKey = "connectOnLaunch"
    private static let readinessTimeout: Duration = .seconds(60)
    private static let settleTimeout: Duration = .seconds(15)

    private static var task: Task<Void, Never>?

    static var isEnabled: Bool {
        get {
            UserDefaults.standard.bool(forKey: defaultsKey)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: defaultsKey)
        }
    }

    static func start(container: AppContainer, operations: Operations, license: LicenseController) {
        guard isEnabled, license.isActivated, task == nil else { return }
        task = Task {
            let tunnel = container.tunnel
            let isReady = await IntentPolling.wait(upTo: readinessTimeout) {
                Task.isCancelled || (container.configurationStore.isLoaded && tunnel.isManagerReady)
            }
            guard isReady, !Task.isCancelled else { return }

            await tunnel.awaitSettled(timeout: settleTimeout)
            guard !Task.isCancelled else { return }
            guard tunnel.rawStatus == .disconnected || tunnel.rawStatus == .invalid else { return }

            tunnel.startError = nil
            operations.tunnel.connect()
        }
    }

    static func cancel() {
        task?.cancel()
    }
}
