//
//  ShortcutActionPerformer.swift
//  Anywhere
//
//  Created by NodePassProject on 11/23/26.
//

import SwiftUI
import NetworkExtension
import AnywhereCore
import AnywhereData

final class ShortcutActionPerformer {
    private let container: AppContainer
    private let operations: Operations
    private let settings: AppSettings
    private let license: LicenseController

    init(container: AppContainer, operations: Operations, settings: AppSettings, license: LicenseController) {
        self.container = container
        self.operations = operations
        self.settings = settings
        self.license = license
    }

    var canToggleVPN: Bool {
        let tunnel = container.tunnel
        return tunnel.isManagerReady
            && container.configurationStore.hasConfigurations
            && !tunnel.rawStatus.isTransitioning
    }

    func perform(_ action: ShortcutAction) {
        switch action {
        case .toggleVPN:
            guard canToggleVPN else { return }
            if container.tunnel.rawStatus != .connected, !license.isActivated {
                openWindow(id: "main")
                license.present()
                return
            }
            container.tunnel.startError = nil
            operations.tunnel.toggle()
        case .openAnywhere:
            openWindow(id: "main")
        case .openGatewayUtility:
            openWindow(id: GatewayUtilityView.windowID)
        case .openActivityMonitor:
            openWindow(id: ActivityMonitorView.windowID)
        case .setMode(let mode):
            settings.proxyMode = mode
        }
    }

    private func openWindow(id: String) {
        EnvironmentValues().openWindow(id: id)
        NSApplication.shared.activate()
    }
}
