//
//  MITMCertificateController.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import AppKit
import Observation
import AnywhereCore
import AnywhereData

@Observable
final class MITMCertificateController {
    @ObservationIgnored private let store = MITMCertificateStore()
    @ObservationIgnored private var activationObserver: Task<Void, Never>?

    private(set) var hasCA = false
    private(set) var isTrusted = false
    private(set) var name: String?

    init() {
        (hasCA, isTrusted) = currentState()
        name = store.certificateName()
        activationObserver = Task { [weak self] in
            for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) {
                guard let self else { return }
                self.refresh()
            }
        }
    }

    deinit {
        activationObserver?.cancel()
    }

    func refresh() {
        let (exists, trustedNow) = currentState()
        name = store.certificateName()
        guard exists != hasCA || trustedNow != isTrusted else { return }
        hasCA = exists
        isTrusted = trustedNow
        AWNotificationCenter.post(.mitm)
    }

    func ensureCA() throws {
        _ = try store.loadOrCreateCA()
        refresh()
    }

    func regenerate() throws {
        _ = try store.regenerate()
        isTrusted = false
        AWNotificationCenter.post(.mitm)
        refresh()
    }

    func importCertificate(_ data: Data, password: String) throws {
        _ = try store.importCA(pkcs12: data, password: password)
        isTrusted = false
        AWNotificationCenter.post(.mitm)
        refresh()
    }

    func delete() {
        store.delete()
        refresh()
    }

    func certificateData() -> Data? {
        store.exportCertificateDER()
    }

    func exportCertificate(password: String) throws -> Data {
        try store.exportPKCS12(password: password)
    }

    private func currentState() -> (hasCA: Bool, isTrusted: Bool) {
        let exists = store.exportCertificateDER() != nil
        return (exists, exists && store.isCATrusted())
    }
}
