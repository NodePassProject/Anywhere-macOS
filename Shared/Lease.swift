//
//  Lease.swift
//  Anywhere
//
//  Created by NodePassProject on 12/11/26.
//

import Foundation
import CryptoKit
import IOKit
import AnywhereCore

// MARK: - Lease

nonisolated struct Lease: Sendable, Equatable {
    static let startOptionKey = "\(AWCore.Identifier.bundle).lease"

    let token: String
    let licenseID: String
    let issuedAt: Date
    let expiresAt: Date
    let licenseExpiresAt: Date?

    init(token: String) throws(LeaseError) {
        let parts = token.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3,
              let payload = Data(base64URLEncoded: parts[1]),
              let signature = Data(base64URLEncoded: parts[2]) else {
            throw .malformed
        }
        guard let publicKey = LeaseAuthority.publicKey(id: String(parts[0])) else {
            throw .unknownSigner
        }
        guard publicKey.isValidSignature(signature, for: payload) else {
            throw .invalidSignature
        }
        guard let claims = try? JSONDecoder().decode(Claims.self, from: payload) else {
            throw .malformed
        }
        guard claims.dev == DeviceIdentity.current else {
            throw .deviceMismatch
        }
        self.token = token
        licenseID = claims.lic
        issuedAt = Date(timeIntervalSince1970: claims.iat)
        expiresAt = Date(timeIntervalSince1970: claims.exp)
        licenseExpiresAt = claims.lexp.map(Date.init(timeIntervalSince1970:))
    }

    func isValid(at date: Date = Date()) -> Bool {
        date < expiresAt
    }

    private struct Claims: Decodable {
        let lic: String
        let dev: String
        let iat: TimeInterval
        let exp: TimeInterval
        let lexp: TimeInterval?
    }
}

nonisolated enum LeaseError: Error {
    case missing
    case malformed
    case unknownSigner
    case invalidSignature
    case deviceMismatch
    case expired
}

// MARK: - Authority

nonisolated enum LeaseAuthority {
    private static let publicKeys = [
        "1": "gxczZrJtI+AmRIkSuB4/puNG5iyEIyKIi9P5F/7n0ec=",
    ]

    static func publicKey(id: String) -> Curve25519.Signing.PublicKey? {
        guard let encoded = publicKeys[id], let raw = Data(base64Encoded: encoded) else { return nil }
        return try? Curve25519.Signing.PublicKey(rawRepresentation: raw)
    }
}

// MARK: - Device

nonisolated enum DeviceIdentity {
    static let current: String? = {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        guard service != 0 else { return nil }
        defer { IOObjectRelease(service) }
        let property = IORegistryEntryCreateCFProperty(service, kIOPlatformUUIDKey as CFString, kCFAllocatorDefault, 0)
        guard let uuid = property?.takeRetainedValue() as? String else { return nil }
        let digest = SHA256.hash(data: Data("\(AWCore.Identifier.bundle).license.\(uuid)".utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }()
}

// MARK: - Logging

nonisolated extension LogScope {
    static let license = LogScope(rawValue: "License")
}

// MARK: - Base64URL

private nonisolated extension Data {
    init?(base64URLEncoded string: Substring) {
        var encoded = string.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        encoded += String(repeating: "=", count: (4 - encoded.count % 4) % 4)
        self.init(base64Encoded: encoded)
    }
}
