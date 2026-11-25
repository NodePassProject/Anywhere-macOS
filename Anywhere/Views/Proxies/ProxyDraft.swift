//
//  ProxyDraft.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import Foundation
import AnywhereCore
import AnywhereData

struct ProxyDraft {
    var selectedProtocol: OutboundProtocol = .nowhere
    var name = ""
    var serverAddress = ""
    var serverPort = ""

    var nowhereKey = ""
    var nowhereNetwork: NowhereNetwork = .tcp
    var nowhereMorph = true
    var nowhereGrade: NowhereMorphGrade = .full
    var nowhereCipher: NowhereMorphCipher = .chacha
    var nowhereMorphPrelude: NowhereMorphPrelude = .fade

    var vlessUUID = ""
    var vlessEncryption = "none"
    var vlessFlow = ""
    var vlessTransport = "raw"

    var vlessWebSocketHost = ""
    var vlessWebSocketPath = "/"

    var vlessHTTPUpgradeHost = ""
    var vlessHTTPUpgradePath = "/"

    var vlessGRPCServiceName = ""
    var vlessGRPCAuthority = ""
    var vlessGRPCMode = "gun"
    var vlessGRPCUserAgent = ""

    var vlessXHTTPHost = ""
    var vlessXHTTPPath = "/"
    var vlessXHTTPMode = "auto"
    var vlessXHTTPExtra = ""

    var vlessSecurity = "none"
    var vlessTLSSNI = ""
    var vlessTLSALPN = ""
    var vlessTLSECHEnabled = false
    var vlessTLSECHConfig = ""
    var vlessRealitySNI = ""
    var vlessRealityPublicKey = ""
    var vlessRealityShortId = ""
    var vlessFingerprint: TLSFingerprint = .default

    var vlessXHTTPDownloadEnabled = false
    var vlessXHTTPDownloadAddress = ""
    var vlessXHTTPDownloadPort = ""
    var vlessXHTTPDownloadHost = ""
    var vlessXHTTPDownloadPath = "/"

    var vlessXHTTPDownloadSecurity = "none"
    var vlessXHTTPDownloadTLSSNI = ""
    var vlessXHTTPDownloadTLSALPN = ""
    var vlessXHTTPDownloadRealitySNI = ""
    var vlessXHTTPDownloadRealityPublicKey = ""
    var vlessXHTTPDownloadRealityShortId = ""
    var vlessXHTTPDownloadFingerprint: TLSFingerprint = .default

    var hysteriaPassword = ""
    var hysteriaCC: HysteriaCongestionControl = .brutal
    var hysteriaUploadMbpsText = String(HysteriaCongestionControl.uploadMbpsDefault)
    var hysteriaDownloadMbpsText = String(HysteriaCongestionControl.downloadMbpsDefault)
    var hysteriaObfuscationType = "none"
    var hysteriaObfuscationPassword = ""
    var hysteriaObfuscationMaxText = String(HysteriaObfuscation.geckoMaxPacketSizeDefault)
    var hysteriaObfuscationMinText = String(HysteriaObfuscation.geckoMinPacketSizeDefault)
    var hysteriaSNI = ""

    var sudokuKey = ""
    var sudokuAEADMethod: SudokuAEADMethod = .chacha20Poly1305
    var sudokuPaddingMinText = "5"
    var sudokuPaddingMaxText = "15"
    var sudokuASCIIMode: SudokuASCIIMode = .preferEntropy
    var sudokuCustomTablesText = ""
    var sudokuEnablePureDownlink = true
    var sudokuMultiplex: SudokuMultiplex = .off
    var sudokuHTTPMaskEnabled = true
    var sudokuHTTPMaskMode: SudokuHTTPMaskMode = .legacy
    var sudokuHTTPMaskTLS = false
    var sudokuHTTPMaskHost = ""
    var sudokuHTTPMaskPathRoot = ""
    var sudokuTsumux = false
    var sudokuServerKey = ""
    var sudokuPaddingRateText = "0"
    var sudokuUDP: TsudokuUDP = .on
    var sudokuHTTPHT = false
    var sudokuHTTPHTHost = ""

    var trojanPassword = ""
    var trojanSNI = ""
    var trojanALPN = ""
    var trojanECHEnabled = false
    var trojanECHConfig = ""
    var trojanFingerprint: TLSFingerprint = .default

    var anytlsPassword = ""
    var anytlsSNI = ""
    var anytlsALPN = ""
    var anytlsECHEnabled = false
    var anytlsECHConfig = ""
    var anytlsFingerprint: TLSFingerprint = .default

    var ssPassword = ""
    var ssMethod = "aes-128-gcm"

    var socks5Username = ""
    var socks5Password = ""

    var rfcUsername = ""
    var rfcPassword = ""
    var rfcSecurity = "tls"
    var rfcSNI = ""
    var rfcALPN = ""
    var rfcECHEnabled = false
    var rfcECHConfig = ""
    var rfcFingerprint: TLSFingerprint = .default

    var isNowhere: Bool { selectedProtocol == .nowhere }
    var isVLESS: Bool { selectedProtocol == .vless }
    var isVLESSReality: Bool { vlessSecurity == "reality" }
    var isVLESSTLS: Bool { vlessSecurity == "tls" }
    var isHysteria: Bool { selectedProtocol == .hysteria }
    var isSudoku: Bool { selectedProtocol == .sudoku }
    var isTsumux: Bool { isSudoku && sudokuTsumux }
    var sudokuPaddingRate: Double? {
        Double(sudokuPaddingRateText.replacingOccurrences(of: ",", with: ".")).flatMap { (0...1).contains($0) ? $0 : nil }
    }
    var isTrojan: Bool { selectedProtocol == .trojan }
    var isAnyTLS: Bool { selectedProtocol == .anytls }
    var isShadowsocks: Bool { selectedProtocol == .shadowsocks }
    var isSOCKS5: Bool { selectedProtocol == .socks5 }
    var isRFC: Bool { selectedProtocol == .rfc }
    var isRFCTLS: Bool { rfcSecurity == "tls" }
    var isDirect: Bool { selectedProtocol == .direct }
    var hasDetachedDownload: Bool { isVLESS && vlessTransport == "xhttp" && vlessXHTTPDownloadEnabled }

    init() {}

    init(_ configuration: ProxyConfiguration) {
        selectedProtocol = configuration.outboundProtocol
        name = configuration.name
        serverAddress = configuration.serverAddress
        serverPort = String(configuration.serverPort)
        if case .nowhere(let nowhere) = configuration.outbound {
            nowhereKey = nowhere.key
            nowhereNetwork = nowhere.network
            nowhereMorph = nowhere.morph
            nowhereGrade = nowhere.grade
            nowhereCipher = nowhere.cipher
            nowhereMorphPrelude = nowhere.morphPrelude
        }
        if let vless = configuration.vless {
            vlessUUID = vless.uuid.uuidString
            vlessEncryption = vless.encryption
            vlessFlow = vless.flow ?? ""
        } else {
            vlessUUID = configuration.id.uuidString
        }
        if isVLESS {
            vlessTransport = configuration.xrayTransportLayer.tag
            vlessSecurity = configuration.xraySecurityLayer.tag

            switch configuration.xrayTransportLayer {
            case .ws(let ws):
                vlessWebSocketHost = ws.host
                vlessWebSocketPath = ws.path
            case .httpUpgrade(let httpUpgrade):
                vlessHTTPUpgradeHost = httpUpgrade.host
                vlessHTTPUpgradePath = httpUpgrade.path
            case .grpc(let grpc):
                vlessGRPCServiceName = grpc.serviceName
                vlessGRPCAuthority = grpc.authority
                vlessGRPCMode = grpc.multiMode ? "multi" : "gun"
                vlessGRPCUserAgent = grpc.userAgent
            case .xhttp(let xhttp):
                vlessXHTTPHost = xhttp.host
                vlessXHTTPPath = xhttp.path
                vlessXHTTPMode = xhttp.mode.rawValue
                vlessXHTTPExtra = xhttp.encodedExtra
                if let download = xhttp.downloadSettings {
                    vlessXHTTPDownloadEnabled = true
                    vlessXHTTPDownloadAddress = download.serverAddress
                    vlessXHTTPDownloadPort = String(download.serverPort)
                    vlessXHTTPDownloadSecurity = download.security
                    if let tls = download.tls {
                        vlessXHTTPDownloadTLSSNI = tls.serverName
                        vlessXHTTPDownloadTLSALPN = tls.alpn?.joined(separator: ",") ?? ""
                        vlessXHTTPDownloadFingerprint = tls.fingerprint
                    }
                    if let reality = download.reality {
                        vlessXHTTPDownloadRealitySNI = reality.serverName
                        vlessXHTTPDownloadRealityPublicKey = reality.publicKey.base64URLEncodedString()
                        vlessXHTTPDownloadRealityShortId = reality.shortId.hexEncodedString()
                        vlessXHTTPDownloadFingerprint = reality.fingerprint
                    }
                    vlessXHTTPDownloadHost = download.xhttp.host
                    vlessXHTTPDownloadPath = download.xhttp.path
                }
            default:
                break
            }

            switch configuration.xraySecurityLayer {
            case .tls(let tls):
                vlessTLSSNI = tls.serverName
                vlessTLSALPN = tls.alpn?.joined(separator: ",") ?? ""
                vlessTLSECHEnabled = tls.echEnabled
                vlessTLSECHConfig = tls.echConfig ?? ""
                vlessFingerprint = tls.fingerprint
            case .reality(let reality):
                vlessRealitySNI = reality.serverName
                vlessRealityPublicKey = reality.publicKey.base64URLEncodedString()
                vlessRealityShortId = reality.shortId.hexEncodedString()
                vlessFingerprint = reality.fingerprint
            default:
                break
            }
        }

        switch configuration.outbound {
        case .nowhere, .vless, .direct:
            break
        case .hysteria(let hysteria):
            hysteriaPassword = hysteria.password
            hysteriaCC = hysteria.congestionControl
            hysteriaUploadMbpsText = String(hysteria.uploadMbps)
            hysteriaDownloadMbpsText = String(hysteria.downloadMbps)
            if let obfuscation = hysteria.obfuscation {
                hysteriaObfuscationType = obfuscation.typeTag
                hysteriaObfuscationPassword = obfuscation.password
                if case .gecko(_, let minPacketSize, let maxPacketSize) = obfuscation {
                    hysteriaObfuscationMaxText = String(maxPacketSize)
                    hysteriaObfuscationMinText = String(minPacketSize)
                }
            }
            hysteriaSNI = hysteria.serverName
        case .sudoku(let sudoku):
            sudokuKey = sudoku.key
            sudokuAEADMethod = sudoku.aeadMethod
            sudokuPaddingMinText = String(sudoku.paddingMin)
            sudokuPaddingMaxText = String(sudoku.paddingMax)
            sudokuASCIIMode = sudoku.asciiMode
            sudokuCustomTablesText = sudoku.customTables.joined(separator: ",")
            sudokuEnablePureDownlink = sudoku.enablePureDownlink
            sudokuMultiplex = sudoku.multiplex
            sudokuHTTPMaskEnabled = !sudoku.httpMask.disable
            sudokuHTTPMaskMode = sudoku.httpMask.mode
            sudokuHTTPMaskTLS = sudoku.httpMask.tls
            sudokuHTTPMaskHost = sudoku.httpMask.host
            sudokuHTTPMaskPathRoot = sudoku.httpMask.pathRoot
            sudokuTsumux = sudoku.tsumux
            sudokuServerKey = sudoku.serverKey
            sudokuPaddingRateText = String(sudoku.paddingRate)
            sudokuUDP = sudoku.udp
            sudokuHTTPHT = sudoku.httpht
            sudokuHTTPHTHost = sudoku.httphtHost
        case .trojan(let trojan):
            let tls = trojan.tlsConfiguration ?? TLSConfiguration(serverName: "")
            trojanPassword = trojan.password
            trojanSNI = tls.serverName
            trojanALPN = tls.alpn?.joined(separator: ",") ?? ""
            trojanECHEnabled = tls.echEnabled
            trojanECHConfig = tls.echConfig ?? ""
            trojanFingerprint = tls.fingerprint
        case .anytls(let anytls):
            let tls = anytls.tlsConfiguration ?? TLSConfiguration(serverName: "")
            anytlsPassword = anytls.password
            anytlsSNI = tls.serverName
            anytlsALPN = tls.alpn?.joined(separator: ",") ?? ""
            anytlsECHEnabled = tls.echEnabled
            anytlsECHConfig = tls.echConfig ?? ""
            anytlsFingerprint = tls.fingerprint
        case .shadowsocks(let shadowsocks):
            ssPassword = shadowsocks.password
            ssMethod = shadowsocks.method
        case .socks5(let socks5):
            socks5Username = socks5.username ?? ""
            socks5Password = socks5.password ?? ""
        case .rfc(let rfc):
            rfcUsername = rfc.username ?? ""
            rfcPassword = rfc.password ?? ""
            rfcSecurity = rfc.securityLayer.tag
            if let tls = rfc.tlsConfiguration {
                rfcSNI = tls.serverName
                rfcALPN = tls.alpn?.joined(separator: ",") ?? ""
                rfcECHEnabled = tls.echEnabled
                rfcECHConfig = tls.echConfig ?? ""
                rfcFingerprint = tls.fingerprint
            }
        }
    }

    // MARK: - Validation

    var isValid: Bool {
        guard !name.isEmpty else { return false }
        if isDirect { return true }
        guard !serverAddress.isEmpty else { return false }
        if isNowhere {
            return !nowhereKey.isEmpty && (UInt16(serverPort) ?? 0) != 0
        }
        guard UInt16(serverPort) != nil else { return false }
        switch selectedProtocol {
        case .vless:
            guard UUID(vlessString: vlessUUID) != nil else { return false }
            if isVLESSReality {
                guard !vlessRealitySNI.isEmpty, !vlessRealityPublicKey.isEmpty,
                      Data(base64URLEncoded: vlessRealityPublicKey) != nil else { return false }
            }
            if hasDetachedDownload {
                guard !vlessXHTTPDownloadAddress.isEmpty, UInt16(vlessXHTTPDownloadPort) != nil else { return false }
                if vlessXHTTPDownloadSecurity == "reality", vlessXHTTPDownloadRealityPublicKey.isEmpty { return false }
            }
            return true
        case .hysteria:
            if hysteriaPassword.isEmpty { return false }
            if hysteriaCC == .brutal {
                guard let up = Int(hysteriaUploadMbpsText), HysteriaCongestionControl.uploadMbpsRange.contains(up),
                      let down = Int(hysteriaDownloadMbpsText), HysteriaCongestionControl.downloadMbpsRange.contains(down)
                else { return false }
            }
            return true
        case .sudoku:
            if sudokuTsumux {
                guard sudokuPaddingRate != nil else { return false }
                return SudokuConfiguration.isTsudokuKey(sudokuServerKey) && SudokuConfiguration.isTsudokuKey(sudokuKey)
            }
            guard !sudokuKey.isEmpty else { return false }
            guard let min = Int(sudokuPaddingMinText), let max = Int(sudokuPaddingMaxText) else { return false }
            return (0...100).contains(min) && min <= max && max <= 100
        case .trojan:
            return !trojanPassword.isEmpty
        case .anytls:
            return !anytlsPassword.isEmpty
        case .shadowsocks:
            return !ssPassword.isEmpty
        case .socks5:
            return true
        case .rfc:
            return !rfcUsername.contains(":")
        case .nowhere, .direct:
            return true
        }
    }

    // MARK: - Configuration

    func configuration(replacing existing: ProxyConfiguration?) -> ProxyConfiguration? {
        let port: UInt16
        if isDirect {
            port = 0
        } else {
            guard let parsedPort = UInt16(serverPort), !isNowhere || parsedPort != 0 else { return nil }
            port = parsedPort
        }

        let bareAddress = serverAddress.hasPrefix("[") && serverAddress.hasSuffix("]")
            ? String(serverAddress.dropFirst().dropLast())
            : serverAddress

        let outbound: Outbound
        switch selectedProtocol {
        case .nowhere:
            outbound = .nowhere(NowhereConfiguration(
                key: nowhereKey,
                network: nowhereNetwork,
                morph: nowhereMorph,
                morphPrelude: nowhereMorphPrelude,
                cipher: nowhereCipher,
                grade: nowhereGrade
            ))
        case .vless:
            guard let uuid = UUID(vlessString: vlessUUID), let security = vlessSecurityLayer else { return nil }
            outbound = .vless(VLESSConfiguration(
                uuid: uuid,
                encryption: vlessEncryption,
                flow: vlessFlow.isEmpty ? nil : vlessFlow,
                transport: vlessTransportLayer,
                security: security
            ))
        case .hysteria:
            outbound = .hysteria(HysteriaConfiguration(
                password: hysteriaPassword,
                congestionControl: hysteriaCC,
                uploadMbps: Int(hysteriaUploadMbpsText) ?? HysteriaCongestionControl.uploadMbpsDefault,
                downloadMbps: Int(hysteriaDownloadMbpsText) ?? HysteriaCongestionControl.downloadMbpsDefault,
                obfuscation: HysteriaObfuscation.make(
                    type: hysteriaObfuscationType == "none" ? nil : hysteriaObfuscationType,
                    password: hysteriaObfuscationPassword,
                    geckoMinPacketSize: Int(hysteriaObfuscationMinText),
                    geckoMaxPacketSize: Int(hysteriaObfuscationMaxText)
                ),
                serverName: hysteriaSNI.isEmpty ? bareAddress : hysteriaSNI
            ))
        case .sudoku:
            outbound = .sudoku(SudokuConfiguration(
                key: sudokuKey,
                aeadMethod: sudokuAEADMethod,
                paddingMin: Int(sudokuPaddingMinText) ?? 5,
                paddingMax: Int(sudokuPaddingMaxText) ?? 15,
                asciiMode: sudokuASCIIMode,
                customTables: sudokuCustomTablesText
                    .split(separator: ",")
                    .map { String($0).trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty },
                enablePureDownlink: sudokuEnablePureDownlink,
                multiplex: sudokuMultiplex,
                httpMask: SudokuHTTPMaskConfiguration(
                    disable: !sudokuHTTPMaskEnabled,
                    mode: sudokuHTTPMaskMode,
                    tls: sudokuHTTPMaskTLS,
                    host: sudokuHTTPMaskHost,
                    pathRoot: sudokuHTTPMaskPathRoot
                ),
                tsumux: sudokuTsumux,
                serverKey: sudokuServerKey,
                paddingRate: sudokuPaddingRate ?? 0,
                udp: sudokuUDP,
                httpht: sudokuHTTPHT,
                httphtHost: sudokuHTTPHTHost
            ))
        case .trojan:
            outbound = .trojan(TrojanConfiguration(
                password: trojanPassword,
                tls: Self.tlsConfiguration(
                    sni: trojanSNI.isEmpty ? bareAddress : trojanSNI,
                    alpn: trojanALPN,
                    echEnabled: trojanECHEnabled,
                    echConfig: trojanECHConfig,
                    fingerprint: trojanFingerprint
                )
            ))
        case .anytls:
            outbound = .anytls(AnyTLSConfiguration(
                password: anytlsPassword,
                securityLayer: .tls(Self.tlsConfiguration(
                    sni: anytlsSNI.isEmpty ? bareAddress : anytlsSNI,
                    alpn: anytlsALPN,
                    echEnabled: anytlsECHEnabled,
                    echConfig: anytlsECHConfig,
                    fingerprint: anytlsFingerprint
                )),
                inheritingTuningFrom: existing?.anytls
            ))
        case .shadowsocks:
            outbound = .shadowsocks(ShadowsocksConfiguration(password: ssPassword, method: ssMethod))
        case .socks5:
            outbound = .socks5(SOCKS5Configuration(
                username: socks5Username.isEmpty ? nil : socks5Username,
                password: socks5Password.isEmpty ? nil : socks5Password
            ))
        case .rfc:
            let securityLayer: GenericSecurityLayer = isRFCTLS
                ? .tls(Self.tlsConfiguration(
                    sni: rfcSNI.isEmpty ? bareAddress : rfcSNI,
                    alpn: rfcALPN,
                    echEnabled: rfcECHEnabled,
                    echConfig: rfcECHConfig,
                    fingerprint: rfcFingerprint
                ))
                : .none
            outbound = .rfc(RFCConfiguration(
                username: rfcUsername.isEmpty ? nil : rfcUsername,
                password: rfcPassword.isEmpty ? nil : rfcPassword,
                securityLayer: securityLayer
            ))
        case .direct:
            outbound = .direct(DirectConfiguration())
        }

        return ProxyConfiguration(
            id: existing?.id ?? UUID(),
            name: name,
            serverAddress: isDirect ? "" : bareAddress,
            serverPort: port,
            subscriptionId: existing?.subscriptionId,
            outbound: outbound
        )
    }

    private static func tlsConfiguration(sni: String, alpn: String, echEnabled: Bool, echConfig: String, fingerprint: TLSFingerprint) -> TLSConfiguration {
        let ech = echConfig.trimmingCharacters(in: .whitespacesAndNewlines)
        return TLSConfiguration(
            serverName: sni,
            alpn: alpn.isEmpty ? nil : alpn.split(separator: ",").map { String($0) },
            echEnabled: echEnabled,
            echConfig: echEnabled && !ech.isEmpty ? ech : nil,
            fingerprint: fingerprint
        )
    }

    private var vlessSecurityLayer: XraySecurityLayer? {
        if isVLESSReality {
            guard let publicKey = Data(base64URLEncoded: vlessRealityPublicKey) else { return nil }
            return .reality(RealityConfiguration(
                serverName: vlessRealitySNI,
                publicKey: publicKey,
                shortId: Data(hexString: vlessRealityShortId) ?? Data(),
                fingerprint: vlessFingerprint
            ))
        }
        if isVLESSTLS {
            return .tls(Self.tlsConfiguration(
                sni: vlessTLSSNI.isEmpty ? serverAddress : vlessTLSSNI,
                alpn: vlessTLSALPN,
                echEnabled: vlessTLSECHEnabled,
                echConfig: vlessTLSECHConfig,
                fingerprint: vlessFingerprint
            ))
        }
        return XraySecurityLayer.none
    }

    private var vlessTransportLayer: XrayTransportLayer {
        switch vlessTransport {
        case "ws":
            return .ws(WebSocketConfiguration(
                host: vlessWebSocketHost.isEmpty ? serverAddress : vlessWebSocketHost,
                path: vlessWebSocketPath.isEmpty ? "/" : vlessWebSocketPath
            ))
        case "httpupgrade":
            return .httpUpgrade(HTTPUpgradeConfiguration(
                host: vlessHTTPUpgradeHost.isEmpty ? serverAddress : vlessHTTPUpgradeHost,
                path: vlessHTTPUpgradePath.isEmpty ? "/" : vlessHTTPUpgradePath
            ))
        case "grpc":
            return .grpc(GRPCConfiguration(
                serviceName: vlessGRPCServiceName,
                authority: vlessGRPCAuthority,
                multiMode: vlessGRPCMode == "multi",
                userAgent: vlessGRPCUserAgent
            ))
        case "xhttp":
            let mode = XHTTPMode(rawValue: vlessXHTTPMode) ?? .auto
            var parameters: [String: String] = [
                "host": vlessXHTTPHost.isEmpty ? serverAddress : vlessXHTTPHost,
                "path": vlessXHTTPPath,
                "mode": mode.rawValue
            ]
            var extra: [String: Any] = [:]
            if !vlessXHTTPExtra.isEmpty, let data = vlessXHTTPExtra.data(using: .utf8),
               let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                extra = parsed
            }
            if let download = xhttpDownloadSettings {
                extra["downloadSettings"] = download
            }
            if !extra.isEmpty,
               let data = try? JSONSerialization.data(withJSONObject: extra, options: [.sortedKeys]),
               let json = String(data: data, encoding: .utf8) {
                parameters["extra"] = json
            }
            return XHTTPConfiguration.parse(from: parameters, serverAddress: serverAddress).map { .xhttp($0) } ?? .raw
        default:
            return .raw
        }
    }

    private var xhttpDownloadSettings: [String: Any]? {
        guard vlessXHTTPDownloadEnabled,
              !vlessXHTTPDownloadAddress.isEmpty,
              let port = UInt16(vlessXHTTPDownloadPort) else { return nil }
        var download: [String: Any] = [
            "address": vlessXHTTPDownloadAddress,
            "port": Int(port),
            "security": vlessXHTTPDownloadSecurity
        ]
        switch vlessXHTTPDownloadSecurity {
        case "tls":
            var tls: [String: Any] = ["fingerprint": vlessXHTTPDownloadFingerprint.rawValue]
            if !vlessXHTTPDownloadTLSSNI.isEmpty { tls["serverName"] = vlessXHTTPDownloadTLSSNI }
            let alpn = vlessXHTTPDownloadTLSALPN
                .split(separator: ",")
                .map { String($0).trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            if !alpn.isEmpty { tls["alpn"] = alpn }
            download["tlsSettings"] = tls
        case "reality":
            download["realitySettings"] = [
                "serverName": vlessXHTTPDownloadRealitySNI,
                "publicKey": vlessXHTTPDownloadRealityPublicKey,
                "shortId": vlessXHTTPDownloadRealityShortId,
                "fingerprint": vlessXHTTPDownloadFingerprint.rawValue
            ]
        default:
            break
        }
        var xhttpSettings: [String: Any] = [:]
        if !vlessXHTTPDownloadHost.isEmpty { xhttpSettings["host"] = vlessXHTTPDownloadHost }
        if !vlessXHTTPDownloadPath.isEmpty, vlessXHTTPDownloadPath != "/" { xhttpSettings["path"] = vlessXHTTPDownloadPath }
        if !xhttpSettings.isEmpty { download["xhttpSettings"] = xhttpSettings }
        return download
    }
}
