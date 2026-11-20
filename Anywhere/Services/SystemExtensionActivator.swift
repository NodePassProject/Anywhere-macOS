//
//  SystemExtensionActivator.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import Foundation
import Observation
import SystemExtensions
import AnywhereCore
import AnywhereData

nonisolated private let logger = AnywhereLogger(category: "SystemExtensionActivator")

@MainActor
@Observable
final class SystemExtensionActivator {
    enum State: Equatable {
        case idle
        case requesting
        case needsUserApproval
        case activated
        case willCompleteAfterReboot
        case failed(String)
    }

    let identifier: String
    private(set) var state: State = .idle

    @ObservationIgnored private var delegate: ActivationRequestDelegate?
    @ObservationIgnored private var waiters: [CheckedContinuation<Void, Never>] = []

    init(identifier: String) {
        self.identifier = identifier
    }

    var isBlocked: Bool {
        switch state {
        case .needsUserApproval, .willCompleteAfterReboot, .failed: true
        case .idle, .requesting, .activated: false
        }
    }

    func statusText(for status: VPNStatus) -> String {
        status == .disconnected && isBlocked ? VPNStatus.invalid.localizedText : status.localizedText
    }

    func activate() async {
        switch state {
        case .activated, .willCompleteAfterReboot:
            return
        case .requesting:
            await withCheckedContinuation { waiters.append($0) }
            return
        case .idle, .needsUserApproval, .failed:
            break
        }

        state = .requesting
        let delegate = ActivationRequestDelegate { [weak self] event in
            Task { @MainActor [weak self] in self?.handle(event) }
        }
        self.delegate = delegate
        let request = OSSystemExtensionRequest.activationRequest(forExtensionWithIdentifier: identifier, queue: .main)
        request.delegate = delegate
        OSSystemExtensionManager.shared.submitRequest(request)
        await withCheckedContinuation { waiters.append($0) }
    }

    private func handle(_ event: ActivationRequestDelegate.Event) {
        switch event {
        case .needsUserApproval:
            logger.info(.systemExtension, "Waiting for user approval")
            state = .needsUserApproval
        case .finished(let result):
            logger.info(.systemExtension, "Activation finished (\(result.rawValue))")
            state = result == .willCompleteAfterReboot ? .willCompleteAfterReboot : .activated
        case .failed(let error):
            logger.error(.systemExtension, "Activation failed: \(error.localizedDescription)")
            state = .failed(Self.failureReason(for: error))
        }
        let waiters = self.waiters
        self.waiters = []
        for waiter in waiters { waiter.resume() }
    }

    private static func failureReason(for error: any Error) -> String {
        if let error = error as? OSSystemExtensionError, error.code == .unsupportedParentBundleLocation {
            return String(localized: "Move Anywhere to the Applications folder, then open it again.")
        }
        return error.localizedDescription
    }
}

nonisolated private final class ActivationRequestDelegate: NSObject, OSSystemExtensionRequestDelegate, Sendable {
    enum Event: Sendable {
        case needsUserApproval
        case finished(OSSystemExtensionRequest.Result)
        case failed(any Error)
    }

    private let onEvent: @Sendable (Event) -> Void

    init(onEvent: @escaping @Sendable (Event) -> Void) {
        self.onEvent = onEvent
    }

    func request(
        _ request: OSSystemExtensionRequest,
        actionForReplacingExtension existing: OSSystemExtensionProperties,
        withExtension ext: OSSystemExtensionProperties
    ) -> OSSystemExtensionRequest.ReplacementAction {
        .replace
    }

    func requestNeedsUserApproval(_ request: OSSystemExtensionRequest) {
        onEvent(.needsUserApproval)
    }

    func request(_ request: OSSystemExtensionRequest, didFinishWithResult result: OSSystemExtensionRequest.Result) {
        onEvent(.finished(result))
    }

    func request(_ request: OSSystemExtensionRequest, didFailWithError error: any Error) {
        onEvent(.failed(error))
    }
}
