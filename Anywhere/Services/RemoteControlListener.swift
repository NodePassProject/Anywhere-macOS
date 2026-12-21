import Foundation
import Network

@MainActor
final class RemoteControlListener {
    struct Reply: Sendable {
        let status: String
        let body: Data

        init(_ status: String = "200 OK", body: Data = Data(#"{"ok":true}"#.utf8)) {
            self.status = status
            self.body = body
        }

        static func error(_ status: String, _ code: String) -> Reply {
            Reply(status, body: Data("{\"error\":\"\(code)\"}".utf8))
        }

        func packet(keepAlive: Bool) -> Data {
            let connection = keepAlive ? "keep-alive" : "close"
            return Data("HTTP/1.1 \(status)\r\nContent-Type: application/json\r\nCache-Control: no-store\r\nContent-Length: \(body.count)\r\nConnection: \(connection)\r\n\r\n".utf8) + body
        }
    }

    private let listener: NWListener
    private let authority: String
    private let isPrivateNetwork: Bool
    private let peer: IPv4Address?
    private var token: String
    private let handle: (String, String) async -> Reply
    private var connections: [UUID: (connection: NWConnection, timeout: DispatchSourceTimer)] = [:]
    private var isStopped = false

    init(
        token: String,
        network: RemoteNetwork? = nil,
        onFailure: @escaping @MainActor () -> Void,
        handle: @escaping (String, String) async -> Reply
    ) throws {
        self.token = token
        self.handle = handle
        authority = network?.authority ?? "127.0.0.1:8788"
        isPrivateNetwork = network != nil
        peer = network?.peer
        let parameters = network?.parameters() ?? NWParameters.tcp
        if network == nil {
            parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: 8788)
        }
        listener = try NWListener(using: parameters)
        listener.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .waiting:
                Task { @MainActor in
                    guard let self, !self.isStopped else { return }
                    onFailure()
                }
            default:
                break
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            Task { @MainActor in
                guard let self else { connection.cancel(); return }
                self.accept(connection)
            }
        }
        listener.start(queue: .main)
    }

    func rotateToken(_ newToken: String) {
        token = newToken
        closeConnections()
    }

    func stop() {
        isStopped = true
        listener.cancel()
        closeConnections()
    }

    private func closeConnections() {
        for id in Array(connections.keys) { close(id) }
    }

    private func accept(_ connection: NWConnection) {
        guard !isStopped, connections.count < 16 else { connection.cancel(); return }
        if isPrivateNetwork {
            guard case .hostPort(.ipv4(let address), _) = connection.endpoint,
                  RemoteNetwork.privateAddress(address.rawValue.map { String($0) }.joined(separator: ".")) != nil,
                  peer.map({ address.rawValue == $0.rawValue }) ?? true else {
                connection.cancel()
                return
            }
        }
        let id = UUID()
        let timeout = DispatchSource.makeTimerSource(queue: .main)
        timeout.setEventHandler { [weak self] in
            MainActor.assumeIsolated { self?.close(id) }
        }
        timeout.schedule(deadline: .now() + 15)
        connections[id] = (connection, timeout)
        timeout.activate()
        connection.start(queue: .main)
        receive(id, on: connection, buffer: Data())
    }

    private func receive(_ id: UUID, on connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096 - buffer.count) { [weak self] chunk, _, ended, error in
            Task { @MainActor in
                guard let self, let entry = self.connections[id] else { return }
                let data = buffer + (chunk ?? Data())
                if let delimiter = data.range(of: Data("\r\n\r\n".utf8)) {
                    entry.timeout.schedule(deadline: .now() + 100)
                    let (reply, reuse) = await self.respond(headers: data[..<delimiter.lowerBound], hasBody: delimiter.upperBound != data.endIndex)
                    guard self.connections[id] != nil else { return }
                    let keepAlive = reuse && !ended && error == nil
                    connection.send(content: reply.packet(keepAlive: keepAlive), completion: .contentProcessed { [weak self] sendError in
                        Task { @MainActor in
                            guard let self, let entry = self.connections[id] else { return }
                            guard keepAlive, sendError == nil else { self.close(id); return }
                            entry.timeout.schedule(deadline: .now() + 15)
                            self.receive(id, on: entry.connection, buffer: Data())
                        }
                    })
                } else if ended || error != nil || data.count >= 4096 {
                    self.close(id)
                } else {
                    self.receive(id, on: connection, buffer: data)
                }
            }
        }
    }

    private func respond(headers: Data, hasBody: Bool) async -> (Reply, Bool) {
        let badRequest = (Reply.error("400 Bad Request", "request"), false)
        guard !hasBody, let text = String(data: headers, encoding: .utf8) else { return badRequest }
        let lines = text.components(separatedBy: "\r\n")
        let request = lines[0].split(separator: " ")
        guard request.count == 3, request[2] == "HTTP/1.1" else { return badRequest }
        var fields: [String: String] = [:]
        for line in lines.dropFirst() {
            let parts = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard parts.count == 2 else { return badRequest }
            let name = parts[0].lowercased()
            guard fields[name] == nil else { return badRequest }
            fields[name] = parts[1].trimmingCharacters(in: .whitespaces)
        }
        guard fields["host"] == authority, fields["transfer-encoding"] == nil,
              (fields["content-length"] ?? "0") == "0" else { return badRequest }
        guard let authorization = fields["authorization"], matchesToken(authorization) else {
            return (.error("401 Unauthorized", "unauthorized"), false)
        }
        let reply = await handle(String(request[0]), String(request[1]))
        return (reply, fields["connection"]?.lowercased() == "keep-alive")
    }

    private func matchesToken(_ authorization: String) -> Bool {
        let expected = ("Bearer " + token).utf8
        let received = authorization.utf8
        guard received.count == expected.count else { return false }
        return zip(expected, received).reduce(UInt8(0)) { difference, pair in
            difference | (pair.0 ^ pair.1)
        } == 0
    }

    private func close(_ id: UUID) {
        guard let entry = connections.removeValue(forKey: id) else { return }
        entry.timeout.cancel()
        entry.connection.cancel()
    }
}
