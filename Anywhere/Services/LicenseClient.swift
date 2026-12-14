//
//  LicenseClient.swift
//  Anywhere
//
//  Created by NodePassProject on 12/11/26.
//

import Foundation

nonisolated struct LicenseClient: Sendable {
    enum Operation: String, Sendable {
        case activate
        case renew
    }

    private static let server: URL = {
        #if DEBUG
        if let override = UserDefaults.standard.string(forKey: "licenseServer").flatMap(URL.init(string:)) {
            return override
        }
        #endif
        return URL(string: "https://license.anywhere-proxy.com")!
    }()

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        return URLSession(configuration: configuration)
    }()

    func request(_ operation: Operation, key: String, device: String) async throws(LicenseError) -> String {
        guard let (data, status) = await post("v1/\(operation.rawValue)", Request(key: key, device: device, version: Self.version)) else {
            throw .serverUnreachable
        }
        let body = try? JSONDecoder().decode(Response.self, from: data)
        if status == 200, let lease = body?.lease {
            return lease
        }
        if let refusal = body?.error.flatMap(LicenseRefusal.init(rawValue:)) {
            throw .refused(refusal)
        }
        throw status == 200 ? .unexpectedResponse : .serverUnreachable
    }

    func recover(email: String) async throws(LicenseRecoveryError) {
        guard let (_, status) = await post("v1/recover", Recovery(email: email)) else {
            throw .serverUnreachable
        }
        switch status {
        case 202:
            return
        case 400:
            throw .invalidEmail
        case 429:
            throw .rateLimited
        default:
            throw (200..<300).contains(status) ? .unexpectedResponse : .serverUnreachable
        }
    }

    private func post(_ path: String, _ body: some Encodable) async -> (Data, Int)? {
        var request = URLRequest(url: Self.server.appending(path: path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try? JSONEncoder().encode(body)

        guard let (data, response) = try? await Self.session.data(for: request),
              let status = (response as? HTTPURLResponse)?.statusCode else {
            return nil
        }
        return (data, status)
    }

    private static let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""

    private struct Request: Encodable {
        let key: String
        let device: String
        let version: String
    }

    private struct Recovery: Encodable {
        let email: String
    }

    private struct Response: Decodable {
        let lease: String?
        let error: String?
    }
}
