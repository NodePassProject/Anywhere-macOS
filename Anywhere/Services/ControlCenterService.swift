//
//  ControlCenterService.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import Foundation
import Observation
import NetworkExtension
import WidgetKit
import AnywhereCore
import AnywhereData

final class ControlCenterService {
    private let container: AppContainer
    private let operations: Operations
    private var requestObserver: Task<Void, Never>?
    private var settingsObserver: Task<Void, Never>?
    private var publishedProxyMode = AWCore.getProxyMode()

    init(container: AppContainer, operations: Operations) {
        self.container = container
        self.operations = operations

        let signals = ControlCenterBridge.requestSignals()
        requestObserver = Task { [weak self] in
            await self?.handleRequests()
            for await _ in signals {
                guard let self else { return }
                await self.handleRequests()
            }
        }
        settingsObserver = Task { [weak self] in
            for await _ in AWNotificationCenter.observe([.tunnelSettings]) {
                guard let self else { return }
                self.reloadModeControlIfNeeded()
            }
        }
        observeTunnel()
        publishVPNState()
    }

    deinit {
        requestObserver?.cancel()
        settingsObserver?.cancel()
    }

    // MARK: - Requests

    private func handleRequests() async {
        let requests = ControlCenterBridge.takeRequests()
        guard !requests.isEmpty else { return }

        if requests.contains(.applyTunnelSettings) {
            try? await container.awaitTunnelReady()
            AWNotificationCenter.post(.tunnelSettings)
        }
        switch requests.last(where: { $0 != .applyTunnelSettings }) {
        case .connect: await setVPN(on: true)
        case .disconnect: await setVPN(on: false)
        case .applyTunnelSettings, nil: break
        }
    }

    private func setVPN(on: Bool) async {
        defer { publishVPNState() }
        if !on {
            LaunchConnector.cancel()
        }
        do {
            try await container.awaitStoresLoaded()
            try await container.awaitTunnelReady()
        } catch {
            return
        }

        let tunnel = container.tunnel
        await tunnel.awaitSettled(timeout: .seconds(15))
        if on {
            guard tunnel.rawStatus != .connected else { return }
            tunnel.startError = nil
            operations.tunnel.connect()
            _ = await IntentPolling.wait(upTo: .seconds(5)) {
                tunnel.rawStatus != .disconnected || tunnel.startError != nil
            }
        } else {
            guard tunnel.rawStatus != .disconnected, tunnel.rawStatus != .invalid else { return }
            operations.tunnel.disconnect()
        }
    }

    // MARK: - Published State

    private func observeTunnel() {
        withObservationTracking {
            _ = container.tunnel.rawStatus
            _ = container.tunnel.isManagerReady
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.publishVPNState()
                self.observeTunnel()
            }
        }
    }

    private func publishVPNState() {
        let tunnel = container.tunnel
        guard tunnel.isManagerReady else { return }
        let isOn = switch tunnel.rawStatus {
        case .connecting, .connected, .reasserting: true
        case .invalid, .disconnected, .disconnecting: false
        @unknown default: false
        }
        ControlCenterBridge.publishVPNState(isOn)
        ControlCenter.shared.reloadControls(ofKind: ControlCenterBridge.Kind.vpnToggle)
    }

    private func reloadModeControlIfNeeded() {
        let proxyMode = AWCore.getProxyMode()
        guard proxyMode != publishedProxyMode else { return }
        publishedProxyMode = proxyMode
        ControlCenter.shared.reloadControls(ofKind: ControlCenterBridge.Kind.globalModeToggle)
        ControlCenter.shared.reloadControls(ofKind: ControlCenterBridge.Kind.directModeToggle)
    }
}
