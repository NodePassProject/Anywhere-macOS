//
//  AnywhereTunnelProvider.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import Foundation
import NetworkExtension
import AnywhereCore
import AnywhereEngine

nonisolated private let logger = AnywhereLogger(category: "AnywhereTunnelProvider")

final class AnywhereTunnelProvider: PacketTunnelProvider, @unchecked Sendable {

    override func startTunnel(options: [String: NSObject]?) async throws {
        if let data = options?[AWCoreSnapshot.startOptionKey] as? Data {
            do {
                try JSONDecoder().decode(AWCoreSnapshot.self, from: data).apply()
            } catch {
                logger.report("[AWCore] Snapshot apply failed", error: error)
            }
        } else {
            logger.info("[AWCore] No snapshot in start options; using the persisted store")
        }
        try await super.startTunnel(options: options)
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
                logger.report("[AWCore] Snapshot apply failed", error: error)
            }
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
        }
    }
}
