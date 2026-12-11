//
//  AWCoreSnapshot.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import Foundation
import CryptoKit
import AnywhereCore

// MARK: - Payloads

nonisolated struct CompressedPayload: Codable, Sendable, Equatable {
    var digest: String
    var isCompressed: Bool
    var payload: Data

    init?(_ data: Data?) {
        guard let data else { return nil }
        digest = Self.digest(of: data)
        if let compressed = try? (data as NSData).compressed(using: .lzfse) as Data, compressed.count < data.count {
            isCompressed = true
            payload = compressed
        } else {
            isCompressed = false
            payload = data
        }
    }

    func decompressed() -> Data? {
        guard isCompressed else { return payload }
        return try? (payload as NSData).decompressed(using: .lzfse) as Data
    }

    static func digest(of data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

// MARK: - Snapshot

nonisolated struct AWCoreSnapshot: Codable, Sendable {
    static let startOptionKey = "\(AWCore.Identifier.bundle).snapshot"

    var settings: Data?
    var routing: CompressedPayload?
    var mitm: CompressedPayload?
    var certificateAuthority: CertificateAuthoritySnapshot?
    var changes: [AWCore.Change] = []

    static let inlineBlobLimit = 4 * 1024 * 1024

    static func full() throws -> AWCoreSnapshot {
        var snapshot = AWCoreSnapshot(
            settings: try AWCore.settingsSnapshot(),
            routing: CompressedPayload(AWCore.getRoutingData()),
            mitm: CompressedPayload(AWCore.getMITMData()),
            certificateAuthority: .current()
        )
        var budget = inlineBlobLimit
        if let routing = snapshot.routing {
            if routing.payload.count <= budget {
                budget -= routing.payload.count
            } else {
                snapshot.routing = nil
            }
        }
        if let mitm = snapshot.mitm, mitm.payload.count > budget {
            snapshot.mitm = nil
        }
        return snapshot
    }

    static func capture(_ change: AWCore.Change) throws -> AWCoreSnapshot {
        switch change {
        case .routing:
            AWCoreSnapshot(routing: CompressedPayload(AWCore.getRoutingData()), changes: [change])
        case .mitm:
            AWCoreSnapshot(mitm: CompressedPayload(AWCore.getMITMData()), certificateAuthority: .current(), changes: [change])
        case .activeConfiguration, .tunnelSettings, .certificatePolicy:
            AWCoreSnapshot(settings: try AWCore.settingsSnapshot(), changes: [change])
        }
    }

    func apply() throws {
        if let settings {
            try AWCore.applySettingsSnapshot(settings)
        }
        if let data = routing?.decompressed() {
            AWCore.setRoutingData(data)
        }
        if let data = mitm?.decompressed() {
            AWCore.setMITMData(data)
        }
        if let certificateAuthority {
            SnapshotCertificateStorage.apply(certificateAuthority)
        }
        for change in changes {
            AWNotificationCenter.post(change)
        }
    }
}

// MARK: - Provider Messages

nonisolated enum AWCoreMessage: Codable, Sendable {
    case apply(AWCoreSnapshot)
    case reconcile(routingDigest: String?, mitmDigest: String?)
    case wifiNetwork(ssid: String?)
    case lease(String?)
}

nonisolated struct ReconcileResponse: Codable, Sendable {
    var needsRouting = false
    var needsMITM = false
}
