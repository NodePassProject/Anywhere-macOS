//
//  LeaseGate.swift
//  Anywhere
//
//  Created by NodePassProject on 12/11/26.
//

import Foundation
import AnywhereCore

nonisolated enum LeaseGate {
    private static let url = AWCore.Environment.appGroupContainer.appendingPathComponent("lease")

    static func admit(_ token: String?) throws(LeaseError) {
        guard let token = token ?? stored else { throw .missing }
        let lease = try Lease(token: token)
        guard lease.isValid() else { throw .expired }
        store(token)
    }

    static func update(_ token: String?) {
        guard let token else {
            try? FileManager.default.removeItem(at: url)
            return
        }
        guard (try? Lease(token: token)) != nil else { return }
        store(token)
    }

    private static var stored: String? {
        try? String(contentsOf: url, encoding: .utf8)
    }

    private static func store(_ token: String) {
        guard token != stored else { return }
        try? Data(token.utf8).write(to: url, options: .atomic)
    }
}
