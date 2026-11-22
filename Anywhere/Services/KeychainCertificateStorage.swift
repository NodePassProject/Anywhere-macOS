//
//  KeychainCertificateStorage.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import Foundation
import Security
import AnywhereCore

nonisolated struct KeychainCertificateStorage: MITMCertificateStorage {
    private static let service = "com.argsment.Anywhere.MITM"

    private enum Item: String {
        case privateKey = "caPrivateKey"
        case certificate = "caCertificate"
    }

    func generatePrivateKey() throws -> SecKey {
        let key = try CertificateAuthorityKey.generate()
        try writePrivateKey(key)
        return key
    }

    func writePrivateKey(_ key: SecKey) throws {
        guard let data = CertificateAuthorityKey.data(from: key) else {
            throw AnywhereError.certificate(.keyGenerationFailed(detail: "The private key could not be exported."))
        }
        try write(data, to: .privateKey)
    }

    func readPrivateKey() throws -> SecKey {
        try CertificateAuthorityKey.key(from: read(.privateKey))
    }

    func deletePrivateKey() {
        delete(.privateKey)
    }

    func writeCertificate(_ data: Data) throws {
        try write(data, to: .certificate)
    }

    func readCertificate() throws -> Data {
        try read(.certificate)
    }

    func deleteCertificate() {
        delete(.certificate)
    }

    var isTrusted: Bool? { nil }

    // MARK: - Keychain

    private func query(for item: Item) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: Self.service,
            kSecAttrAccount as String: item.rawValue,
            kSecUseDataProtectionKeychain as String: true,
        ]
    }

    private func write(_ data: Data, to item: Item) throws {
        delete(item)
        var attributes = query(for: item)
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(attributes as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw AnywhereError.certificate(.keychainWriteFailed(status: status))
        }
    }

    private func read(_ item: Item) throws -> Data {
        var query = query(for: item)
        query[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        guard status == errSecSuccess, let data = result as? Data else {
            throw AnywhereError.certificate(.keychainReadFailed(status: status))
        }
        return data
    }

    private func delete(_ item: Item) {
        SecItemDelete(query(for: item) as CFDictionary)
    }
}
