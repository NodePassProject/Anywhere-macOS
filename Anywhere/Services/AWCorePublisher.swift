//
//  AWCorePublisher.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import Foundation
import NetworkExtension
import Observation
import AnywhereCore
import AnywhereData

nonisolated private let logger = AnywhereLogger(category: "AWCorePublisher")

@MainActor
final class AWCorePublisher {
    private let tunnel: TunnelController
    private let wifi: WiFiNetworkMonitor
    private var observer: Task<Void, Never>?
    private var wifiRequestObserver: Task<Void, Never>?
    private var queue: Task<Void, Never>?
    private var wasConnected = false

    init(tunnel: TunnelController, wifi: WiFiNetworkMonitor) {
        self.tunnel = tunnel
        self.wifi = wifi
        observer = Task { [weak self] in
            for await change in AWNotificationCenter.observe() {
                guard let self else { return }
                self.publish(change)
            }
        }
        wifiRequestObserver = Task { [weak self] in
            for await _ in WiFiNetworkRequest.observe() {
                guard let self else { return }
                self.publishWiFiNetwork()
            }
        }
        wifi.onChange = { [weak self] in self?.publishWiFiNetwork() }
        observeStatus()
    }

    deinit {
        observer?.cancel()
        wifiRequestObserver?.cancel()
    }

    // MARK: - Changes

    private var hasSession: Bool {
        switch tunnel.rawStatus {
        case .connecting, .connected, .reasserting: true
        case .invalid, .disconnected, .disconnecting: false
        @unknown default: false
        }
    }

    private func publish(_ change: AWCore.Change) {
        guard hasSession else { return }
        do {
            enqueue(.apply(try AWCoreSnapshot.capture(change)))
        } catch {
            logger.report(.awCore, "Snapshot capture failed", error: error)
        }
    }

    private func enqueue(_ message: AWCoreMessage) {
        let previous = queue
        queue = Task { [tunnel] in
            await previous?.value
            _ = await Self.send(message, over: tunnel)
        }
    }

    private static func send(_ message: AWCoreMessage, over tunnel: TunnelController) async -> Data? {
        guard let data = try? JSONEncoder().encode(message) else { return nil }
        guard let response = await tunnel.sendRaw(data) else {
            logger.warning(.awCore, "Message was not delivered")
            return nil
        }
        return response
    }

    // MARK: - Lease

    func publishLease(_ token: String?) {
        guard hasSession else { return }
        enqueue(.lease(token))
    }

    // MARK: - Wi-Fi Network

    private func publishWiFiNetwork() {
        guard hasSession else { return }
        let previous = queue
        queue = Task { [tunnel, wifi] in
            await previous?.value
            _ = await Self.send(.wifiNetwork(ssid: wifi.currentSSID), over: tunnel)
        }
    }

    // MARK: - Reconcile After Connect

    private func observeStatus() {
        withObservationTracking {
            _ = tunnel.rawStatus
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.statusDidChange()
                self.observeStatus()
            }
        }
    }

    private func statusDidChange() {
        let isConnected = tunnel.rawStatus == .connected
        defer { wasConnected = isConnected }
        guard isConnected, !wasConnected else { return }
        reconcile()
        publishWiFiNetwork()
    }

    private func reconcile() {
        let previous = queue
        queue = Task { [tunnel] in
            await previous?.value
            let routing = AWCore.getRoutingData()
            let mitm = AWCore.getMITMData()
            let probe = AWCoreMessage.reconcile(
                routingDigest: routing.map(CompressedPayload.digest),
                mitmDigest: mitm.map(CompressedPayload.digest)
            )
            guard let data = await Self.send(probe, over: tunnel),
                  let response = try? JSONDecoder().decode(ReconcileResponse.self, from: data) else { return }
            if response.needsRouting, let routing {
                _ = await Self.send(.apply(AWCoreSnapshot(routing: CompressedPayload(routing), changes: [.routing])), over: tunnel)
            }
            if response.needsMITM, let mitm {
                _ = await Self.send(.apply(AWCoreSnapshot(mitm: CompressedPayload(mitm), changes: [.mitm])), over: tunnel)
            }
        }
    }
}
