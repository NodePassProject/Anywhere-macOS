import Foundation
import NetworkExtension
import Observation
import AnywhereCore
import AnywhereData

@MainActor
@Observable
final class RemoteControlService {
    private typealias Reply = RemoteControlListener.Reply

    private let container: AppContainer
    private let operations: Operations
    private let settings: AppSettings
    private var listener: RemoteControlListener?
    private var networkListener: RemoteControlListener?
    @ObservationIgnored private var isHandling = false
    private(set) var networkToken: String?
    private(set) var networkEndpoint: String?
    private(set) var networkClient: String?
    private(set) var networkFailed = false
    private(set) var token: String?
    private(set) var failed = false
    var isEditingRouting = false

    init(container: AppContainer, operations: Operations, settings: AppSettings) {
        self.container = container
        self.operations = operations
        self.settings = settings
    }

    func setEnabled(_ enabled: Bool) {
        guard enabled != (listener != nil) else { return }
        stopNetwork()
        listener?.stop()
        listener = nil
        token = nil
        failed = false
        guard enabled else { return }
        let key = Self.makeToken()
        do {
            listener = try RemoteControlListener(token: key) { [weak self] in
                self?.setEnabled(false)
                self?.failed = true
            } handle: { [weak self] method, path in
                guard let self else { return .error("503 Service Unavailable", "unavailable") }
                return await self.respond(method: method, path: path)
            }
            token = key
        } catch {
            failed = true
        }
    }

    private static func makeToken() -> String {
        UUID().uuidString + UUID().uuidString
    }

    enum NetworkCertificate {
        case pkcs12(Data, password: String)
        case gatewayCA
    }

    func startNetwork(host: String, client: String, certificate: NetworkCertificate) {
        guard listener != nil, networkListener == nil else { return }
        let network: RemoteNetwork?
        switch certificate {
        case .pkcs12(let data, let password):
            network = RemoteNetwork(host: host, client: client, pkcs12: data, password: password)
        case .gatewayCA:
            network = RemoteNetwork.usingGatewayCA(host: host, client: client, password: Self.makeToken())
        }
        guard let network else {
            networkFailed = true
            return
        }
        let key = Self.makeToken()
        do {
            networkListener = try RemoteControlListener(token: key, network: network) { [weak self] in
                self?.stopNetwork()
                self?.networkFailed = true
            } handle: { [weak self] method, path in
                guard let self else { return .error("503 Service Unavailable", "unavailable") }
                return await self.respond(method: method, path: path)
            }
            networkToken = key
            networkEndpoint = "https://" + network.authority
            networkClient = client.isEmpty ? nil : client
            networkFailed = false
        } catch {
            networkFailed = true
        }
    }

    func stopNetwork() {
        networkListener?.stop()
        networkListener = nil
        networkToken = nil
        networkEndpoint = nil
        networkClient = nil
        networkFailed = false
    }

    static func validCustomToken(_ token: String) -> Bool {
        (24...128).contains(token.utf8.count) && token.utf8.allSatisfy { byte in
            switch byte {
            case 48...57, 65...90, 97...122, 45, 46, 95, 126: true
            default: false
            }
        }
    }

    func rotateNetworkToken() { _ = replaceToken(Self.makeToken(), forNetwork: true) }

    func rotateToken() { _ = replaceToken(Self.makeToken(), forNetwork: false) }

    @discardableResult
    func replaceToken(_ key: String, forNetwork: Bool) -> Bool {
        guard Self.validCustomToken(key), let target = forNetwork ? networkListener : listener else { return false }
        if forNetwork {
            guard key != token else { return false }
            networkToken = key
        } else {
            guard key != networkToken else { return false }
            token = key
        }
        target.rotateToken(key)
        return true
    }

    private func respond(method: String, path: String) async -> Reply {
        guard !isHandling else { return .error("409 Conflict", "busy") }
        isHandling = true
        defer { isHandling = false }
        let unavailable = Reply.error("409 Conflict", "unavailable")
        let tunnel = container.tunnel
        do {
            switch (method, path) {
            case ("GET", "/api/status"):
                let status = await statusSnapshot()
                return Reply(body: try JSONEncoder().encode(status))
            case ("GET", "/api/rules"):
                guard container.configurationStore.isLoaded else { return unavailable }
                let routing = RemoteRouting(container: container)
                return Reply(body: try routing.snapshot())
            case ("POST", _) where path.hasPrefix("/api/rules/"):
                guard container.configurationStore.isLoaded else { return unavailable }
                guard !isEditingRouting else { return .error("409 Conflict", "routingBusy") }
                let routing = RemoteRouting(container: container)
                let parts = path.dropFirst("/api/rules/".count).split(separator: "/", omittingEmptySubsequences: false)
                guard parts.count == 2,
                      let result = try routing.assign(id: String(parts[0]), policy: String(parts[1]), using: operations.routingRuleSets) else {
                    return .error("409 Conflict", "routingChanged")
                }
                return Reply(body: result)
            case ("GET", "/api/proxies"):
                guard container.configurationStore.isLoaded else { return unavailable }
                let proxies = ProxyCatalog(container: container).entities.map {
                    Proxy(id: $0.id, name: $0.name, selected: $0.isSelected, kind: $0.kind.rawValue)
                }
                return Reply(body: try JSONEncoder().encode(proxies))
            case ("GET", "/api/connections"):
                guard container.configurationStore.isLoaded else { return unavailable }
                let snapshot = await connectionSnapshot(tunnel: tunnel)
                return Reply(body: try JSONEncoder().encode(snapshot))
            case ("POST", "/api/connect"):
                guard tunnel.isManagerReady, container.configurationStore.isLoaded,
                      container.selection.selectedConfiguration != nil else { return unavailable }
                if tunnel.rawStatus == .connected { return Reply() }
                guard !tunnel.rawStatus.isTransitioning else { return unavailable }
                tunnel.startError = nil
                operations.tunnel.connect()
                try await tunnel.awaitConnected(timeout: .seconds(20))
            case ("POST", "/api/disconnect"):
                guard tunnel.isManagerReady else { return unavailable }
                LaunchConnector.cancel()
                operations.tunnel.disconnect()
                try await tunnel.awaitDisconnected(timeout: .seconds(10))
            case ("POST", "/api/subscriptions/refresh"):
                guard container.configurationStore.isLoaded else { return unavailable }
                guard !isEditingRouting else { return .error("409 Conflict", "routingBusy") }
                _ = try await RefreshAllSubscriptionsIntent.refresh(container: container, operations: operations)
            case ("POST", _) where path.hasPrefix("/api/mode/"):
                guard let mode = ProxyMode(rawValue: String(path.dropFirst("/api/mode/".count))) else { return unavailable }
                settings.proxyMode = mode
            case ("POST", _) where path.hasPrefix("/api/proxies/"):
                guard container.configurationStore.isLoaded,
                      let id = UUID(uuidString: String(path.dropFirst("/api/proxies/".count))),
                      let proxy = ProxyCatalog(container: container).entity(for: id) else { return unavailable }
                try ProxySelector.select(proxy, container: container, operations: operations)
            default:
                return .error("404 Not Found", "unknown")
            }
            return Reply()
        } catch {
            return .error("502 Bad Gateway", "failed")
        }
    }

    private func statusSnapshot() async -> Status {
        let tunnel = container.tunnel
        var stats: Traffic?
        var connections: ConnectionTotals?
        var mode = settings.proxyMode
        if tunnel.isTunnelActive, let data = await tunnel.send(.fetchStats),
           let snapshot = try? JSONDecoder().decode(TunnelSummary.self, from: data), tunnel.isTunnelActive {
            mode = snapshot.proxyMode ?? mode
            stats = Traffic(bytesIn: snapshot.bytesIn, bytesOut: snapshot.bytesOut)
            connections = ConnectionTotals(tcp: snapshot.tcpConnectionCount, udp: snapshot.udpConnectionCount)
        }
        let state = switch tunnel.rawStatus {
        case .connected: "connected"
        case .connecting, .reasserting: "connecting"
        case .disconnecting: "disconnecting"
        case .disconnected, .invalid: "disconnected"
        @unknown default: "unknown"
        }
        let selection = container.selection
        return Status(
            state: tunnel.isManagerReady ? state : "unknown",
            mode: mode.rawValue,
            selectedId: selection.selectedChainId ?? selection.selectedConfiguration?.id,
            stats: stats,
            connections: connections,
            connect: tunnel.isManagerReady && selection.selectedConfiguration != nil,
            disconnect: tunnel.isManagerReady,
            refresh: container.configurationStore.isLoaded
        )
    }

    private struct Status: Encodable {
        let backend = "native"
        let modes = ProxyMode.allCases.map(\.rawValue)
        let state: String
        let mode: String
        let selectedId: UUID?
        let stats: Traffic?
        let connections: ConnectionTotals?
        let connect: Bool
        let disconnect: Bool
        let refresh: Bool
    }

    private struct TunnelSummary: Decodable {
        let bytesIn: Int64
        let bytesOut: Int64
        let tcpConnectionCount: Int
        let udpConnectionCount: Int
        let proxyMode: ProxyMode?

        enum CodingKeys: String, CodingKey {
            case bytesIn, bytesOut, tcpConnectionCount, udpConnectionCount, proxyMode
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            bytesIn = try container.decode(Int64.self, forKey: .bytesIn)
            bytesOut = try container.decode(Int64.self, forKey: .bytesOut)
            tcpConnectionCount = try container.decodeIfPresent(Int.self, forKey: .tcpConnectionCount) ?? 0
            udpConnectionCount = try container.decodeIfPresent(Int.self, forKey: .udpConnectionCount) ?? 0
            proxyMode = try? container.decodeIfPresent(ProxyMode.self, forKey: .proxyMode)
        }
    }

    private struct ConnectionTotals: Encodable {
        let tcp: Int
        let udp: Int
    }

    private struct ActiveConnection: Encodable {
        let id: UUID
        let host: String
        let port: UInt16
        let protocolName: String
        let state: String
        let routeTarget: String
        let ruleSetName: String?
        let bytesIn: Int64
        let bytesOut: Int64
        let device: String?
    }

    private struct ConnectionsSnapshot: Encodable {
        let tcp: Int
        let udp: Int
        let active: [ActiveConnection]
    }

    private static func protocolName(_ value: TunnelRequestProtocol) -> String { value.rawValue }

    private static func connectionState(_ value: TunnelRequestState) -> String { value.rawValue }

    private static func routeTargetKey(_ value: RouteTarget) -> String { value.storageKey }

    private func connectionSnapshot(tunnel: TunnelController) async -> ConnectionsSnapshot {
        guard tunnel.isTunnelActive,
              let statsData = await tunnel.send(.fetchStats),
              let stats = try? JSONDecoder().decode(TunnelSummary.self, from: statsData),
              let requestsData = await tunnel.send(.fetchRequests),
              let requests = try? JSONDecoder().decode(RequestsResponse.self, from: requestsData) else {
            return ConnectionsSnapshot(tcp: 0, udp: 0, active: [])
        }
        let active = requests.requests.filter { $0.state != .closed }.suffix(200).map { request in
            ActiveConnection(
                id: request.id,
                host: request.host,
                port: request.port,
                protocolName: Self.protocolName(request.protocol),
                state: Self.connectionState(request.state),
                routeTarget: Self.routeTargetKey(request.routeTarget),
                ruleSetName: request.ruleSetName,
                bytesIn: request.bytesIn,
                bytesOut: request.bytesOut,
                device: request.device
            )
        }
        return ConnectionsSnapshot(tcp: stats.tcpConnectionCount, udp: stats.udpConnectionCount, active: active)
    }

    private struct Traffic: Encodable {
        let bytesIn: Int64
        let bytesOut: Int64
    }

    private struct Proxy: Encodable {
        let id: UUID
        let name: String
        let selected: Bool
        let kind: String
        let selectable = true
    }
}
