//
//  ActivityMonitorModel.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import Foundation
import Observation
import AnywhereCore
import AnywhereData

@Observable
final class ActivityMonitorModel {
    struct Request: Identifiable, Equatable {
        enum `Protocol` {
            case tcp
            case udp
            case quic
            case unknown
        }

        let id: UUID
        let timestamp: Date
        let process: SourceProcess?
        let `protocol`: `Protocol`
        let host: String
        let port: UInt16
        let routeTarget: RouteTarget
        let ruleSetName: String?
        let defaultRouteTarget: RouteTarget?
    }

    struct Log: Identifiable, Equatable {
        let id: UUID
        let timestamp: Date
        let level: TunnelLogLevel
        let message: String
    }

    private(set) var requests: [Request] = []
    private(set) var logs: [Log] = []

    @ObservationIgnored private var requestHistory = History()
    @ObservationIgnored private var logHistory = History()

    private static let capacity = 2000

    func poll(using tunnel: TunnelController) async {
        await pollRequests(using: tunnel)
        await pollLogs(using: tunnel)
    }

    func clearRequests() {
        requestHistory.clear(upTo: requests.map(\.timestamp).max())
        requests = []
    }

    func clearLogs() {
        logHistory.clear(upTo: logs.map(\.timestamp).max())
        logs = []
    }

    // MARK: - Polling

    private func pollRequests(using tunnel: TunnelController) async {
        guard let response = await tunnel.send(.fetchRequests),
              !Task.isCancelled,
              let payload = try? JSONDecoder().decode(RequestsResponse.self, from: response) else { return }

        let added = payload.requests
            .filter { requestHistory.insert($0.id, timestamp: $0.timestamp) }
            .map { entry in
                Request(
                    id: entry.id,
                    timestamp: Date(timeIntervalSinceReferenceDate: entry.timestamp),
                    process: entry.process.map(SourceProcess.init),
                    protocol: Self.requestProtocol(for: entry),
                    host: entry.host,
                    port: entry.port,
                    routeTarget: entry.routeTarget,
                    ruleSetName: entry.ruleSetName,
                    defaultRouteTarget: entry.defaultRouteTarget
                )
            }
        guard !added.isEmpty else { return }

        var requests = requests + added
        let overflow = requests.count - Self.capacity
        if overflow > 0 {
            requestHistory.forget(requests.prefix(overflow).map { (id: $0.id, timestamp: $0.timestamp) })
            requests.removeFirst(overflow)
        }
        self.requests = requests
    }

    private func pollLogs(using tunnel: TunnelController) async {
        guard let response = await tunnel.send(.fetchLogs),
              !Task.isCancelled,
              let payload = try? JSONDecoder().decode(LogsResponse.self, from: response) else { return }

        let added = payload.logs
            .filter { logHistory.insert($0.id, timestamp: $0.timestamp) }
            .map { entry in
                Log(
                    id: entry.id,
                    timestamp: Date(timeIntervalSinceReferenceDate: entry.timestamp),
                    level: entry.level,
                    message: entry.message
                )
            }
        guard !added.isEmpty else { return }

        var logs = logs + added
        let overflow = logs.count - Self.capacity
        if overflow > 0 {
            logHistory.forget(logs.prefix(overflow).map { (id: $0.id, timestamp: $0.timestamp) })
            logs.removeFirst(overflow)
        }
        self.logs = logs
    }

    private static func requestProtocol(for entry: TunnelRequestEntry) -> Request.`Protocol` {
        switch entry.protocol {
        case .tcp: .tcp
        case .udp: entry.port == 443 ? .quic : .udp
        case .unknown: .unknown
        }
    }
}

// MARK: - History

extension ActivityMonitorModel {
    /// Tracks which entries are already shown, and the point before which entries were dropped,
    /// so entries the tunnel still holds are neither duplicated nor restored after Clear.
    private struct History {
        private var ids = Set<UUID>()
        private var cutoff = -TimeInterval.infinity

        mutating func insert(_ id: UUID, timestamp: TimeInterval) -> Bool {
            guard timestamp > cutoff else { return false }
            return ids.insert(id).inserted
        }

        mutating func forget(_ entries: [(id: UUID, timestamp: Date)]) {
            for entry in entries {
                ids.remove(entry.id)
                cutoff = max(cutoff, entry.timestamp.timeIntervalSinceReferenceDate)
            }
        }

        mutating func clear(upTo timestamp: Date?) {
            ids.removeAll()
            if let timestamp {
                cutoff = max(cutoff, timestamp.timeIntervalSinceReferenceDate)
            }
        }
    }
}
