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
        let device: String?
        let `protocol`: `Protocol`
        let host: String
        let port: UInt16
        let routeTarget: RouteTarget
        let ruleSetName: String?
        let defaultRouteTarget: RouteTarget?
        let state: TunnelRequestState
        let endedAt: Date?
        let bytesIn: Int64
        let bytesOut: Int64
        let closeReason: TunnelRequestCloseReason?
        let closeLayer: String?
        let closeDetail: String?
    }

    struct Log: Identifiable, Equatable {
        let id: UUID
        let timestamp: Date
        let level: TunnelLogLevel
        let scope: String
        let subject: String
        let layer: String
        let headline: String
        let stack: [TracedError.Frame]
        let report: String
        let requestID: UUID?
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

        var requests = requests
        var indices: [UUID: Int] = [:]
        indices.reserveCapacity(requests.count)
        for (index, request) in requests.enumerated() {
            indices[request.id] = index
        }

        var changed = false
        for entry in payload.requests {
            if let index = indices[entry.id] {
                let request = Self.request(for: entry)
                if requests[index] != request {
                    requests[index] = request
                    changed = true
                }
            } else if requestHistory.insert(entry.id, timestamp: entry.timestamp) {
                requests.append(Self.request(for: entry))
                changed = true
            }
        }
        guard changed else { return }

        let overflow = requests.count - Self.capacity
        if overflow > 0 {
            requestHistory.forget(requests.prefix(overflow).map { (id: $0.id, timestamp: $0.timestamp) })
            requests.removeFirst(overflow)
        }
        self.requests = requests
    }

    private static func request(for entry: TunnelRequestEntry) -> Request {
        Request(
            id: entry.id,
            timestamp: Date(timeIntervalSinceReferenceDate: entry.timestamp),
            process: entry.process.map(SourceProcess.init),
            device: entry.device,
            protocol: requestProtocol(for: entry),
            host: entry.host,
            port: entry.port,
            routeTarget: entry.routeTarget,
            ruleSetName: entry.ruleSetName,
            defaultRouteTarget: entry.defaultRouteTarget,
            state: entry.state,
            endedAt: entry.endedAt.map(Date.init(timeIntervalSinceReferenceDate:)),
            bytesIn: entry.bytesIn,
            bytesOut: entry.bytesOut,
            closeReason: entry.closeReason,
            closeLayer: entry.closeLayer,
            closeDetail: entry.closeDetail
        )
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
                    scope: entry.scope ?? "",
                    subject: entry.subject ?? "",
                    layer: entry.layer ?? "",
                    headline: entry.headline,
                    stack: entry.stack,
                    report: entry.report,
                    requestID: entry.requestID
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
