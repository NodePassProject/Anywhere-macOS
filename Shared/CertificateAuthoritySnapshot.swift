//
//  CertificateAuthoritySnapshot.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import Foundation
import Security
import AnywhereCore

// MARK: - Snapshot

nonisolated struct CertificateAuthoritySnapshot: Codable, Sendable, Equatable {
    var privateKey: Data?
    var certificateDER: Data?
    var isTrusted = false

    static func current() -> CertificateAuthoritySnapshot {
        let store = MITMCertificateStore()
        guard let (privateKey, certificateDER) = store.loadCA(),
              let keyData = CertificateAuthorityKey.data(from: privateKey) else {
            return CertificateAuthoritySnapshot()
        }
        return CertificateAuthoritySnapshot(
            privateKey: keyData,
            certificateDER: certificateDER,
            isTrusted: store.isCATrusted()
        )
    }
}

// MARK: - Key

nonisolated enum CertificateAuthorityKey {
    private static let rsaPrivateKeyPrefix: UInt8 = 0x30

    static func generate() throws -> SecKey {
        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeySizeInBits as String: 256,
        ]
        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateRandomKey(attributes as CFDictionary, &error) else {
            throw AnywhereError.certificate(.keyGenerationFailed(detail: description(of: error)))
        }
        return key
    }

    static func key(from data: Data) throws -> SecKey {
        let attributes: [String: Any] = [
            kSecAttrKeyType as String: data.first == rsaPrivateKeyPrefix ? kSecAttrKeyTypeRSA : kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeyClass as String: kSecAttrKeyClassPrivate,
        ]
        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateWithData(data as CFData, attributes as CFDictionary, &error) else {
            throw AnywhereError.certificate(.keyGenerationFailed(detail: description(of: error)))
        }
        return key
    }

    static func data(from key: SecKey) -> Data? {
        var error: Unmanaged<CFError>?
        let data = SecKeyCopyExternalRepresentation(key, &error) as Data?
        if data == nil { _ = error?.takeRetainedValue() }
        return data
    }

    private static func description(of error: Unmanaged<CFError>?) -> String {
        (error?.takeRetainedValue()).flatMap { CFErrorCopyDescription($0) as String? } ?? "unknown"
    }
}

// MARK: - Extension Storage

nonisolated struct SnapshotCertificateStorage: MITMCertificateStorage {
    private static let privateKeyKey = "certificateAuthority.privateKey"
    private static let certificateKey = "certificateAuthority.certificate"
    private static let isTrustedKey = "certificateAuthority.isTrusted"

    private var settings: any SettingsStore { AWCore.environment.settings }

    static func apply(_ snapshot: CertificateAuthoritySnapshot) {
        AWCore.environment.settings.merge([
            privateKeyKey: snapshot.privateKey,
            certificateKey: snapshot.certificateDER,
            isTrustedKey: snapshot.isTrusted,
        ])
    }

    func generatePrivateKey() throws -> SecKey {
        throw AnywhereError.certificate(.keyGenerationFailed(detail: "The certificate authority is provided by the app."))
    }

    func writePrivateKey(_ key: SecKey) throws {
        throw AnywhereError.certificate(.keyGenerationFailed(detail: "The certificate authority is provided by the app."))
    }

    func readPrivateKey() throws -> SecKey {
        guard let data = settings.object(forKey: Self.privateKeyKey) as? Data else {
            throw AnywhereError.certificate(.keychainReadFailed(status: errSecItemNotFound))
        }
        return try CertificateAuthorityKey.key(from: data)
    }

    func deletePrivateKey() {
        settings.removeObject(forKey: Self.privateKeyKey)
    }

    func writeCertificate(_ data: Data) throws {
        settings.set(data, forKey: Self.certificateKey)
    }

    func readCertificate() throws -> Data {
        guard let data = settings.object(forKey: Self.certificateKey) as? Data else {
            throw AnywhereError.certificate(.keychainReadFailed(status: errSecItemNotFound))
        }
        return data
    }

    func deleteCertificate() {
        settings.removeObject(forKey: Self.certificateKey)
    }

    var isTrusted: Bool? {
        settings.bool(forKey: Self.isTrustedKey)
    }
}
