//
//  LicenseController.swift
//  Anywhere
//
//  Created by NodePassProject on 12/11/26.
//

import Foundation
import Observation
import AnywhereCore

nonisolated private let logger = AnywhereLogger(category: "LicenseController")

@MainActor
@Observable
final class LicenseController {
    struct Prompt: Identifiable {
        let id = UUID()
        let key: String?
    }

    private static let leaseDefaultsKey = "license.lease"
    private static let refusalDefaultsKey = "license.refusal"
    private static let renewalAge: TimeInterval = 3 * 24 * 60 * 60
    private static let checkInterval: Duration = .seconds(6 * 60 * 60)

    private(set) var lease: Lease?
    private(set) var refusal: LicenseRefusal?
    private(set) var key: String?
    var prompt: Prompt?

    var isActivated: Bool { lease != nil }

    @ObservationIgnored var onLeaseChange: ((String?) -> Void)?
    @ObservationIgnored private let client = LicenseClient()
    @ObservationIgnored private var renewal: Task<LicenseError?, Never>?
    @ObservationIgnored private var schedule: Task<Void, Never>?

    init() {
        let defaults = UserDefaults.standard
        lease = defaults.string(forKey: Self.leaseDefaultsKey).flatMap { try? Lease(token: $0) }
        refusal = defaults.string(forKey: Self.refusalDefaultsKey).flatMap(LicenseRefusal.init(rawValue:))
        key = LicenseKeychain.read()
        schedule = Task { [weak self] in
            while !Task.isCancelled {
                await self?.renewIfDue()
                try? await Task.sleep(for: Self.checkInterval, tolerance: .seconds(600))
            }
        }
    }

    deinit {
        schedule?.cancel()
    }

    // MARK: - Presentation

    func present(key: String? = nil) {
        prompt = Prompt(key: key)
    }

    // MARK: - Actions

    func activate(key input: String) async throws(LicenseError) {
        let key = LicenseKey.normalized(input)
        let lease = try await request(.activate, key: key)
        LicenseKeychain.write(key)
        self.key = key
        apply(lease)
    }

    func remove() {
        LicenseKeychain.delete()
        key = nil
        clear(refusal: nil)
    }

    func recover(email input: String) async throws(LicenseRecoveryError) {
        let email = LicenseEmail.normalized(input)
        guard LicenseEmail.isValid(email) else { throw .invalidEmail }
        try await client.recover(email: email)
    }

    func authorizeStart() async throws(LicenseError) -> Lease {
        guard let lease else {
            throw refusal.map(LicenseError.refused) ?? .notActivated
        }
        if lease.isValid() {
            return lease
        }
        if let error = await renew() {
            throw error
        }
        guard let renewed = self.lease, renewed.isValid() else {
            throw .notActivated
        }
        return renewed
    }

    // MARK: - Renewal

    private func renewIfDue() async {
        guard let lease, Date().timeIntervalSince(lease.issuedAt) >= Self.renewalAge else { return }
        _ = await renew()
    }

    private func renew() async -> LicenseError? {
        if let renewal {
            return await renewal.value
        }
        let task = Task { await performRenewal() }
        renewal = task
        let error = await task.value
        renewal = nil
        return error
    }

    private func performRenewal() async -> LicenseError? {
        guard let key else { return .notActivated }
        do throws(LicenseError) {
            apply(try await request(.renew, key: key))
            return nil
        } catch {
            if case .refused(let refusal) = error {
                logger.warning(.license, "Renewal refused", cause: refusal.rawValue)
                clear(refusal: refusal)
            }
            return error
        }
    }

    private func request(_ operation: LicenseClient.Operation, key: String) async throws(LicenseError) -> Lease {
        guard let device = DeviceIdentity.current else { throw .deviceUnidentified }
        let token = try await client.request(operation, key: key, device: device)
        guard let lease = try? Lease(token: token) else { throw .unexpectedResponse }
        return lease
    }

    // MARK: - State

    private func apply(_ lease: Lease) {
        self.lease = lease
        refusal = nil
        persist()
        onLeaseChange?(lease.token)
    }

    private func clear(refusal: LicenseRefusal?) {
        lease = nil
        self.refusal = refusal
        persist()
        onLeaseChange?(nil)
    }

    private func persist() {
        let defaults = UserDefaults.standard
        defaults.set(lease?.token, forKey: Self.leaseDefaultsKey)
        defaults.set(refusal?.rawValue, forKey: Self.refusalDefaultsKey)
    }
}
