import AnywhereCore
import CryptoKit
import Foundation
import Network
import Security

struct RemoteNetwork {
    let address: IPv4Address
    let peer: IPv4Address?
    let identity: sec_identity_t
    let authority: String

    static func privateAddress(_ text: String) -> IPv4Address? {
        guard let address = IPv4Address(text), address.interface == nil,
              address.rawValue.map({ String($0) }).joined(separator: ".") == text else { return nil }
        let bytes = address.rawValue
        switch (bytes[0], bytes[1]) {
        case (10, _), (172, 16...31), (192, 168), (100, 64...127): return address
        default: return nil
        }
    }

    init?(host: String, client: String, pkcs12: Data, password: String) {
        guard Self.validAddresses(host: host, client: client),
              let address = Self.privateAddress(host),
              let identity = Self.importIdentity(pkcs12, password: password) else { return nil }
        self.init(address: address, peer: Self.privateAddress(client), identity: identity, host: host)
    }

    static func validAddresses(host: String, client: String) -> Bool {
        privateAddress(host) != nil && (client.isEmpty || (client != host && privateAddress(client) != nil))
    }

    static func usingGatewayCA(host: String, client: String, password: String) -> Self? {
        guard validAddresses(host: host, client: client),
              let address = privateAddress(host) else { return nil }
        let store = MITMCertificateStore()
        guard let ca = store.loadCA(),
              let identity = issueServerIdentity(host: host, ca: ca, serial: store.nextSerial(), password: password)
        else { return nil }
        return Self(address: address, peer: privateAddress(client), identity: identity, host: host)
    }

    static func issueServerIdentity(host: String, ca: MITMCertificateStore.CA, serial: Data, password: String) -> sec_identity_t? {
        let leaf = P256.Signing.PrivateKey()
        let now = Date()
        guard let certificate = try? X509Builder.buildLeafCertificate(
            leafPublicKey: leaf.publicKey,
            caPrivateKey: ca.privateKey,
            caCertificateDER: ca.certificateDER,
            hostname: host,
            serial: serial,
            notBefore: now.addingTimeInterval(-300),
            notAfter: now.addingTimeInterval(7 * 24 * 60 * 60)
        ) else { return nil }

        let attributes: [String: Any] = [
            kSecAttrKeyType as String: kSecAttrKeyTypeECSECPrimeRandom,
            kSecAttrKeyClass as String: kSecAttrKeyClassPrivate,
            kSecAttrKeySizeInBits as String: 256,
        ]
        guard let key = SecKeyCreateWithData(leaf.x963Representation as CFData, attributes as CFDictionary, nil),
              let pkcs12 = try? X509Builder.buildPKCS12(privateKey: key, certificateDER: certificate, password: password)
        else { return nil }
        return importIdentity(pkcs12, password: password)
    }

    private init(address: IPv4Address, peer: IPv4Address?, identity: sec_identity_t, host: String) {
        self.address = address
        self.peer = peer
        self.identity = identity
        authority = host + ":8789"
    }

    private static func importIdentity(_ pkcs12: Data, password: String) -> sec_identity_t? {
        guard !pkcs12.isEmpty else { return nil }
        let options: [String: Any] = [
            kSecImportExportPassphrase as String: password,
            kSecImportToMemoryOnly as String: true
        ]
        var result: CFArray?
        guard SecPKCS12Import(pkcs12 as CFData, options as CFDictionary, &result) == errSecSuccess,
              let items = result as? [[String: Any]], items.count == 1,
              let value = items[0][kSecImportItemIdentity as String] as CFTypeRef?,
              CFGetTypeID(value) == SecIdentityGetTypeID() else { return nil }
        let imported = value as! SecIdentity
        if let chain = items[0][kSecImportItemCertChain as String] as? [SecCertificate], chain.count > 1 {
            return sec_identity_create_with_certificates(imported, Array(chain.dropFirst()) as CFArray)
        }
        return sec_identity_create(imported)
    }

    func parameters() -> NWParameters {
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_min_tls_protocol_version(tls.securityProtocolOptions, .TLSv12)
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, identity)
        let parameters = NWParameters(tls: tls, tcp: NWProtocolTCP.Options())
        parameters.requiredLocalEndpoint = .hostPort(host: .ipv4(address), port: 8789)
        return parameters
    }
}
