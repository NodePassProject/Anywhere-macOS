//
//  SystemExtensionTunnelProvider.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import Foundation
import NetworkExtension
import AnywhereCore
import AnywhereData

@MainActor
final class SystemExtensionTunnelProvider: TunnelProviding {
    static let providerBundleIdentifier = AWCore.Identifier.providerBundle

    let systemExtensionActivator = SystemExtensionActivator(identifier: SystemExtensionTunnelProvider.providerBundleIdentifier)

    private let license: LicenseController
    private var manager: NETunnelProviderManager?
    private var loadedFromPreferences = false

    init(license: LicenseController) {
        self.license = license
    }

    var status: NEVPNStatus {
        guard let manager, loadedFromPreferences else { return .disconnected }
        return manager.connection.status
    }

    func prepare() async {
        await systemExtensionActivator.activate()
        await loadManagerIfNeeded()
    }

    private func loadManagerIfNeeded() async {
        guard manager == nil else { return }
        let managers = try? await NETunnelProviderManager.loadAllFromPreferences()
        guard let existing = managers?.first(where: {
            ($0.protocolConfiguration as? NETunnelProviderProtocol)?.providerBundleIdentifier == Self.providerBundleIdentifier
        }) else { return }
        manager = existing
        loadedFromPreferences = true
    }

    func statusUpdates() -> AsyncStream<NEVPNStatus> {
        AsyncStream { continuation in
            let task = Task { @MainActor [weak self] in
                for await note in NotificationCenter.default.notifications(named: .NEVPNStatusDidChange) {
                    guard let self else { break }
                    guard let connection = note.object as? NEVPNConnection,
                          connection === self.manager?.connection else { continue }
                    continuation.yield(connection.status)
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }

    func start(_ request: TunnelStartRequest) async throws {
        switch systemExtensionActivator.state {
        case .activated:
            break
        case .needsUserApproval:
            throw StartError.awaitingApproval
        case .willCompleteAfterReboot:
            throw StartError.needsRestart
        case .failed(let message):
            throw StartError.activationFailed(message)
        case .idle, .requesting:
            throw StartError.notReady
        }

        let lease = try await license.authorizeStart()

        await loadManagerIfNeeded()
        let manager = self.manager ?? NETunnelProviderManager()

        let tunnelProtocol = NETunnelProviderProtocol()
        tunnelProtocol.providerBundleIdentifier = Self.providerBundleIdentifier
        tunnelProtocol.serverAddress = "Anywhere"
        tunnelProtocol.includeAllNetworks = request.includeAllNetworks
        tunnelProtocol.excludeLocalNetworks = request.excludeLocalNetworks
        tunnelProtocol.excludeAPNs = request.excludeAPNs
        tunnelProtocol.excludeCellularServices = request.excludeCellularServices
        tunnelProtocol.excludeDeviceCommunication = request.excludeDeviceCommunication

        manager.protocolConfiguration = tunnelProtocol
        manager.localizedDescription = "Anywhere"
        manager.isEnabled = true
        // Always-on is not offered on macOS yet: an on-demand start would run without a snapshot.
        manager.isOnDemandEnabled = false
        manager.onDemandRules = nil

        try await manager.saveToPreferences()
        try await manager.loadFromPreferences()
        self.manager = manager
        loadedFromPreferences = true

        let snapshot = try JSONEncoder().encode(AWCoreSnapshot.full())
        try manager.connection.startVPNTunnel(options: [
            AWCoreSnapshot.startOptionKey: snapshot as NSData,
            Lease.startOptionKey: lease.token as NSString,
        ])
    }

    func stop(disablingAlwaysOn: Bool) async {
        manager?.connection.stopVPNTunnel()
    }

    func send(_ data: Data) async -> Data? {
        guard let session = manager?.connection as? NETunnelProviderSession else { return nil }
        return await ProviderMessageConcurrencyBridge.send(data, over: session)
    }
}

extension SystemExtensionTunnelProvider {
    nonisolated enum StartError: LocalizedError {
        case notReady
        case awaitingApproval
        case needsRestart
        case activationFailed(String)

        var errorDescription: String? {
            switch self {
            case .notReady:
                "The network extension is still being activated. Try again in a moment."
            case .awaitingApproval:
                "Approve the Anywhere network extension in System Settings › General › Login Items & Extensions, then connect again."
            case .needsRestart:
                "Restart your Mac to finish installing the network extension."
            case .activationFailed(let message):
                "The network extension could not be activated: \(message)"
            }
        }
    }
}
