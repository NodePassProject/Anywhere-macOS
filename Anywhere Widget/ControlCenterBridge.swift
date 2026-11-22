//
//  ControlCenterBridge.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import Foundation
import notify
import AnywhereCore

nonisolated enum ControlCenterBridge {
    enum Kind {
        static let vpnToggle = "\(AWCore.Identifier.bundle).Widget.VPNToggle"
        static let globalModeToggle = "\(AWCore.Identifier.bundle).Widget.GlobalModeToggle"
        static let directModeToggle = "\(AWCore.Identifier.bundle).Widget.DirectModeToggle"
    }

    enum Request: String, Sendable {
        case connect
        case disconnect
        case applyTunnelSettings
    }

    private static let requestsKey = "controlCenter.requests"
    private static let vpnStateKey = "controlCenter.vpnOn"
    private static let pendingVPNStateKey = "controlCenter.pendingVPNState"
    private static let notificationName = "\(AWCore.Identifier.bundle).controlCenterRequest"

    private static let requestLifetime: TimeInterval = 60
    private static let pendingVPNStateLifetime: TimeInterval = 10

    private static var defaults: UserDefaults {
        UserDefaults(suiteName: AWCore.Identifier.appGroupSuite) ?? .standard
    }

    // MARK: - VPN State

    static var isVPNOn: Bool {
        let defaults = defaults
        if let pending = defaults.dictionary(forKey: pendingVPNStateKey),
           let isOn = pending["isOn"] as? Bool,
           let date = pending["date"] as? Date,
           abs(date.timeIntervalSinceNow) < pendingVPNStateLifetime {
            return isOn
        }
        return defaults.bool(forKey: vpnStateKey)
    }

    static var publishedVPNState: Bool {
        defaults.bool(forKey: vpnStateKey)
    }

    static func publishVPNState(_ isOn: Bool) {
        let defaults = defaults
        defaults.set(isOn, forKey: vpnStateKey)
        defaults.removeObject(forKey: pendingVPNStateKey)
    }

    // MARK: - Requests

    static func send(_ request: Request) {
        let defaults = defaults
        var requests = defaults.array(forKey: requestsKey) ?? []
        requests.append(["request": request.rawValue, "date": Date()])
        defaults.set(requests, forKey: requestsKey)
        switch request {
        case .connect:
            defaults.set(["isOn": true, "date": Date()], forKey: pendingVPNStateKey)
        case .disconnect:
            defaults.set(["isOn": false, "date": Date()], forKey: pendingVPNStateKey)
        case .applyTunnelSettings:
            break
        }
        notify_post(notificationName)
    }

    static func takeRequests() -> [Request] {
        let defaults = defaults
        guard let stored = defaults.array(forKey: requestsKey), !stored.isEmpty else { return [] }
        defaults.removeObject(forKey: requestsKey)
        return stored.compactMap { entry in
            guard let entry = entry as? [String: Any],
                  let date = entry["date"] as? Date,
                  abs(date.timeIntervalSinceNow) < requestLifetime,
                  let rawValue = entry["request"] as? String else { return nil }
            return Request(rawValue: rawValue)
        }
    }

    static func requestSignals() -> AsyncStream<Void> {
        AsyncStream(Void.self, bufferingPolicy: .bufferingNewest(1)) { continuation in
            var token: Int32 = NOTIFY_TOKEN_INVALID
            notify_register_dispatch(notificationName, &token, DispatchQueue.global(qos: .userInitiated)) { _ in
                continuation.yield()
            }
            let registeredToken = token
            continuation.onTermination = { _ in
                notify_cancel(registeredToken)
            }
        }
    }
}
