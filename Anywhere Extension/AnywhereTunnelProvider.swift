//
//  AnywhereTunnelProvider.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import Foundation
import Synchronization
import NetworkExtension
import AnywhereCore
import AnywhereEngine

nonisolated private let logger = AnywhereLogger(category: "AnywhereTunnelProvider")

final class AnywhereTunnelProvider: PacketTunnelProvider, @unchecked Sendable {
    private let kernelForwarding = KernelForwarding(directory: AWCore.Environment.appGroupContainer)
    private let sleepAssertion = SleepAssertion()
    private let isTunnelUp = Mutex(false)

    private func setTunnelUp(_ up: Bool) {
        isTunnelUp.withLock { isUp in
            isUp = up
            setGatewayActive(up && AWCore.getGatewayModeEnabled())
        }
    }

    private func syncGateway() {
        isTunnelUp.withLock { isUp in
            guard isUp else { return }
            setGatewayActive(AWCore.getGatewayModeEnabled())
        }
    }

    private func setGatewayActive(_ active: Bool) {
        kernelForwarding.set(active)
        sleepAssertion.set(active)
    }

    override func startTunnel(options: [String: NSObject]?) async throws {
        do {
            try LeaseGate.admit(options?[Lease.startOptionKey] as? String)
        } catch {
            logger.error(.license, "Lease rejected", cause: String(describing: error))
            throw error
        }
        if let data = options?[AWCoreSnapshot.startOptionKey] as? Data {
            do {
                try JSONDecoder().decode(AWCoreSnapshot.self, from: data).apply()
            } catch {
                logger.report(.awCore, "Snapshot apply failed", error: error)
            }
        } else {
            logger.info(.awCore, "No snapshot in start options; using the persisted store")
        }
        try await super.startTunnel(options: options)
        setTunnelUp(true)
    }

    override func stopTunnel(with reason: NEProviderStopReason) async {
        setTunnelUp(false)
        await super.stopTunnel(with: reason)
    }

    override func handleAppMessage(_ messageData: Data) async -> Data? {
        guard let message = try? JSONDecoder().decode(AWCoreMessage.self, from: messageData) else {
            return await super.handleAppMessage(messageData)
        }
        switch message {
        case .apply(let snapshot):
            do {
                try snapshot.apply()
            } catch {
                logger.report(.awCore, "Snapshot apply failed", error: error)
            }
            syncGateway()
            return Data()
        case .reconcile(let routingDigest, let mitmDigest):
            let response = ReconcileResponse(
                needsRouting: routingDigest != nil && routingDigest != AWCore.getRoutingData().map(CompressedPayload.digest),
                needsMITM: mitmDigest != nil && mitmDigest != AWCore.getMITMData().map(CompressedPayload.digest)
            )
            return try? JSONEncoder().encode(response)
        case .wifiNetwork(let ssid):
            reportWiFiSSID(ssid)
            return Data()
        case .lease(let token):
            LeaseGate.update(token)
            return Data()
        }
    }
}
