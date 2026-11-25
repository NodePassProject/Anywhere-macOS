//
//  ProxyEditorView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct ProxyEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let configuration: ProxyConfiguration?
    let onSave: (ProxyConfiguration) -> Void

    @State private var draft = ProxyDraft()

    init(configuration: ProxyConfiguration? = nil, onSave: @escaping (ProxyConfiguration) -> Void) {
        self.configuration = configuration
        self.onSave = onSave
    }

    var body: some View {
        Form {
            Section {
                field("Name", systemName: "tag.fill", tint: .gray, text: $draft.name, prompt: Text("Name"))
            }

            Section {
                Picker(selection: $draft.selectedProtocol) {
                    Text(verbatim: "Nowhere").tag(OutboundProtocol.nowhere)
                    Text(verbatim: "VLESS").tag(OutboundProtocol.vless)
                    Text(verbatim: "Hysteria").tag(OutboundProtocol.hysteria)
                    Text(verbatim: "Sudoku").tag(OutboundProtocol.sudoku)
                    Text(verbatim: "Trojan").tag(OutboundProtocol.trojan)
                    Text(verbatim: "AnyTLS").tag(OutboundProtocol.anytls)
                    Text(verbatim: "Shadowsocks").tag(OutboundProtocol.shadowsocks)
                    Text(verbatim: "SOCKS5").tag(OutboundProtocol.socks5)
                    Text(verbatim: "RFC").tag(OutboundProtocol.rfc)
                    Text(verbatim: "Direct").tag(OutboundProtocol.direct)
                } label: {
                    label("Protocol", systemName: "arrow.down.left.arrow.up.right.circle.fill", tint: .orange)
                }
            }

            if !draft.isDirect {
                serverSettings
            }

            networkSettings

            if draft.isVLESS {
                xraySecurityLayerSettings
            } else {
                securityLayerSettings
            }

            moreSettings

            if draft.isSudoku && configuration != nil {
                Section {
                    Toggle(isOn: $draft.sudokuTsumux) {
                        label("Tsumux", comment: "Tsumux for Sudoku protocol", systemName: "point.3.connected.trianglepath.dotted", tint: .pink)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 540)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    save()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!draft.isValid)
            }
        }
        .onAppear { loadInitial() }
    }

    // MARK: - Server

    @ViewBuilder
    private var serverSettings: some View {
        Section("Server") {
            field("Address", systemName: "network", tint: .blue, text: $draft.serverAddress, prompt: Text("Address"))
            field("Port", systemName: "123.rectangle", tint: .cyan, text: $draft.serverPort, prompt: Text(verbatim: "443"))
            switch draft.selectedProtocol {
            case .nowhere:
                field("Nowhere.Key", systemName: "key.fill", tint: .green, text: $draft.nowhereKey, prompt: Text("Nowhere.Key"))
            case .vless:
                field("UUID", comment: "UUID for VLESS protocol", systemName: "key.fill", tint: .green, text: $draft.vlessUUID, prompt: Text("UUID", comment: "UUID for VLESS protocol"))
                field("Encryption", comment: "Encryption for VLESS protocol", systemName: "lock.fill", tint: .red, text: $draft.vlessEncryption, prompt: Text(verbatim: "none"))
            case .hysteria:
                field("Password", systemName: "key.fill", tint: .green, text: $draft.hysteriaPassword, prompt: Text("Password"))
                Picker(selection: $draft.hysteriaObfuscationType) {
                    Text("None").tag("none")
                    Text(verbatim: "Salamander").tag("salamander")
                    Text(verbatim: "Gecko").tag("gecko")
                } label: {
                    label("Obfuscation", comment: "Obfuscation for Hysteria protocol", systemName: "theatermasks.fill", tint: .purple)
                }
                if draft.hysteriaObfuscationType != "none" {
                    field("Password", systemName: "key.fill", tint: .green, text: $draft.hysteriaObfuscationPassword, prompt: Text("Password"))
                }
                if draft.hysteriaObfuscationType == "gecko" {
                    field("Maximum Packet Size", comment: "Maximum Packet Size for Hysteria protocol Gecko obfuscation", systemName: "plus.circle.fill", tint: .orange, text: $draft.hysteriaObfuscationMaxText, prompt: Text(verbatim: String(HysteriaObfuscation.geckoMaxPacketSizeDefault)))
                    field("Minimum Packet Size", comment: "Minimum Packet Size for Hysteria protocol Gecko obfuscation", systemName: "minus.circle.fill", tint: .orange, text: $draft.hysteriaObfuscationMinText, prompt: Text(verbatim: String(HysteriaObfuscation.geckoMinPacketSizeDefault)))
                }
            case .sudoku where draft.sudokuTsumux:
                field("Server Key", comment: "Server Key for Sudoku protocol Tsumux feature", systemName: "key.horizontal.fill", tint: .teal, text: $draft.sudokuServerKey, prompt: Text("Server Key", comment: "Server Key for Sudoku protocol Tsumux feature"))
                field("Private Key", comment: "Private Key for Sudoku protocol Tsumux feature", systemName: "key.fill", tint: .green, text: $draft.sudokuKey, prompt: Text("Private Key", comment: "Private Key for Sudoku protocol Tsumux feature"))
                field("Padding Rate", comment: "Padding Rate for Sudoku protocol Tsumux feature", systemName: "plus.circle.fill", tint: .orange, text: $draft.sudokuPaddingRateText, prompt: Text(verbatim: "0"))
            case .sudoku:
                field("Sudoku.Key", systemName: "key.fill", tint: .green, text: $draft.sudokuKey, prompt: Text("Sudoku.Key"))
                Picker(selection: $draft.sudokuAEADMethod) {
                    ForEach(SudokuAEADMethod.allCases, id: \.self) { method in
                        Text(method.displayName).tag(method)
                    }
                } label: {
                    label("AEAD", comment: "AEAD for Sudoku protocol", systemName: "lock.fill", tint: .red)
                }
                field("Maximum Padding", comment: "Maximum Padding for Sudoku protocol", systemName: "plus.circle.fill", tint: .orange, text: $draft.sudokuPaddingMaxText, prompt: Text(verbatim: "15"))
                field("Minimum Padding", comment: "Minimum Padding for Sudoku protocol", systemName: "minus.circle.fill", tint: .orange, text: $draft.sudokuPaddingMinText, prompt: Text(verbatim: "5"))
                Picker(selection: $draft.sudokuASCIIMode) {
                    ForEach(SudokuASCIIMode.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                } label: {
                    label("ASCII Mode", comment: "ASCII Mode for Sudoku protocol", systemName: "gearshape.fill", tint: .gray)
                }
                field("Custom Tables", comment: "Custom Tables for Sudoku protocol", systemName: "square.stack.3d.up.fill", tint: .indigo, text: $draft.sudokuCustomTablesText, prompt: Text("Comma Separated"))
            case .trojan:
                field("Password", systemName: "key.fill", tint: .green, text: $draft.trojanPassword, prompt: Text("Password"))
            case .anytls:
                field("Password", systemName: "key.fill", tint: .green, text: $draft.anytlsPassword, prompt: Text("Password"))
            case .shadowsocks:
                field("Password", systemName: "key.fill", tint: .green, text: $draft.ssPassword, prompt: Text("Password"))
                Picker(selection: $draft.ssMethod) {
                    Text("None").tag("none")
                    Text(verbatim: "AES-128-GCM").tag("aes-128-gcm")
                    Text(verbatim: "AES-256-GCM").tag("aes-256-gcm")
                    Text(verbatim: "ChaCha20-Poly1305").tag("chacha20-ietf-poly1305")
                    Text(verbatim: "BLAKE3-AES-128-GCM").tag("2022-blake3-aes-128-gcm")
                    Text(verbatim: "BLAKE3-AES-256-GCM").tag("2022-blake3-aes-256-gcm")
                    Text(verbatim: "BLAKE3-ChaCha20-Poly1305").tag("2022-blake3-chacha20-poly1305")
                } label: {
                    label("Method", comment: "Method for Shadowsocks protocol", systemName: "lock.fill", tint: .red)
                }
            case .socks5:
                field("Username", systemName: "person.fill", tint: .green, text: $draft.socks5Username, prompt: Text("Username"))
                field("Password", systemName: "key.fill", tint: .green, text: $draft.socks5Password, prompt: Text("Password"))
            case .rfc:
                field("Username", systemName: "person.fill", tint: .green, text: $draft.rfcUsername, prompt: Text("Username"))
                field("Password", systemName: "key.fill", tint: .green, text: $draft.rfcPassword, prompt: Text("Password"))
            case .direct:
                EmptyView()
            }
        }
    }

    // MARK: - Network

    @ViewBuilder
    private var networkSettings: some View {
        switch draft.selectedProtocol {
        case .nowhere:
            Section {
                Picker(selection: $draft.nowhereNetwork) {
                    Text(verbatim: "TCP").tag(NowhereNetwork.tcp)
                    Text(verbatim: "UDP").tag(NowhereNetwork.udp)
                } label: {
                    label("Network", systemName: "network", tint: .blue)
                }
                Toggle(isOn: $draft.nowhereMorph) {
                    label("Morph", systemName: "waveform", tint: .indigo)
                }
                if draft.nowhereMorph {
                    Picker(selection: $draft.nowhereGrade) {
                        ForEach(NowhereMorphGrade.allCases, id: \.self) { grade in
                            Text(grade.displayName).tag(grade)
                        }
                    } label: {
                        label("Grade", systemName: "slider.horizontal.3", tint: .cyan)
                    }
                    Picker(selection: $draft.nowhereCipher) {
                        ForEach(NowhereMorphCipher.allCases, id: \.self) { cipher in
                            Text(cipher.displayName).tag(cipher)
                        }
                    } label: {
                        label("Cipher", systemName: "lock.fill", tint: .red)
                    }
                    Picker(selection: $draft.nowhereMorphPrelude) {
                        ForEach(NowhereMorphPrelude.allCases, id: \.self) { prelude in
                            Text(prelude.displayName).tag(prelude)
                        }
                    } label: {
                        label("Prelude", systemName: "text.line.first.and.arrowtriangle.forward", tint: .orange)
                    }
                }
            }
        case .vless:
            Section {
                Picker(selection: $draft.vlessFlow) {
                    Text("None").tag("")
                    Text("Vision").tag("xtls-rprx-vision")
                } label: {
                    label("Flow", comment: "Flow for VLESS protocol TCP transport", systemName: "arrow.left.arrow.right", tint: .indigo)
                }
            }
            vlessTransportSettings
        case .hysteria:
            Section {
                Picker(selection: $draft.hysteriaCC) {
                    ForEach(HysteriaCongestionControl.allCases, id: \.self) { congestionControl in
                        Text(congestionControl.displayName).tag(congestionControl)
                    }
                } label: {
                    label("Congestion Control", comment: "Congestion control algorithm for Hysteria protocol", systemName: "speedometer", tint: .blue)
                }
                if draft.hysteriaCC == .brutal {
                    field("Upload Speed", comment: "Upload Speed for Hysteria protocol", systemName: "arrow.up.circle.fill", tint: .blue, text: $draft.hysteriaUploadMbpsText, prompt: Text("Mbps"))
                    field("Download Speed", comment: "Download Speed for Hysteria protocol", systemName: "arrow.down.circle.fill", tint: .blue, text: $draft.hysteriaDownloadMbpsText, prompt: Text("Mbps"))
                }
            }
        case .sudoku where draft.sudokuTsumux:
            Section {
                Picker(selection: $draft.sudokuUDP) {
                    ForEach(TsudokuUDP.allCases, id: \.self) { udp in
                        Text(udp.displayName).tag(udp)
                    }
                } label: {
                    label("UDP", systemName: "arrow.up.arrow.down.circle.fill", tint: .teal)
                }
            }
        case .sudoku:
            Section {
                Toggle(isOn: $draft.sudokuEnablePureDownlink) {
                    label("Pure Downlink", comment: "Pure Downlink for Sudoku protocol", systemName: "arrow.down.to.line.compact", tint: .blue)
                }
                Picker(selection: $draft.sudokuMultiplex) {
                    ForEach(SudokuMultiplex.allCases, id: \.self) { mode in
                        Text(mode.displayName).tag(mode)
                    }
                } label: {
                    label("Multiplex", systemName: "rectangle.split.3x1.fill", tint: .teal)
                }
            }
        default:
            EmptyView()
        }
    }

    private var vlessTransportSettings: some View {
        Section("Transport") {
            Picker(selection: $draft.vlessTransport) {
                Text("TCP").tag("raw")
                Text("WebSocket").tag("ws")
                Text("HTTPUpgrade").tag("httpupgrade")
                Text("gRPC").tag("grpc")
                Text("XHTTP").tag("xhttp")
            } label: {
                label("Transport", comment: "Transport for VLESS protocol", systemName: "arrow.triangle.swap", tint: .purple)
            }
            switch draft.vlessTransport {
            case "ws":
                field("Host", systemName: "network", tint: .blue, text: $draft.vlessWebSocketHost, prompt: Text("Host"))
                field("Path", systemName: "point.topleft.down.to.point.bottomright.curvepath", tint: .blue, text: $draft.vlessWebSocketPath, prompt: Text(verbatim: "/"))
            case "httpupgrade":
                field("Host", systemName: "network", tint: .blue, text: $draft.vlessHTTPUpgradeHost, prompt: Text("Host"))
                field("Path", systemName: "point.topleft.down.to.point.bottomright.curvepath", tint: .blue, text: $draft.vlessHTTPUpgradePath, prompt: Text(verbatim: "/"))
            case "grpc":
                field("Service Name", comment: "Service Name for VLESS protocol gRPC transport", systemName: "realtimetext", tint: .mint, text: $draft.vlessGRPCServiceName, prompt: Text("Service Name"))
                field("Authority", comment: "Authority for VLESS protocol gRPC transport", systemName: "person.fill", tint: .green, text: $draft.vlessGRPCAuthority, prompt: Text("Authority"))
                Picker(selection: $draft.vlessGRPCMode) {
                    Text("Gun").tag("gun")
                    Text("Multi").tag("multi")
                } label: {
                    label("Mode", systemName: "gearshape.fill", tint: .gray)
                }
                field("User Agent", systemName: "laptopcomputer", tint: .orange, text: $draft.vlessGRPCUserAgent, prompt: Text("User Agent"))
            case "xhttp":
                field("Host", systemName: "network", tint: .blue, text: $draft.vlessXHTTPHost, prompt: Text("Host"))
                field("Path", systemName: "point.topleft.down.to.point.bottomright.curvepath", tint: .blue, text: $draft.vlessXHTTPPath, prompt: Text(verbatim: "/"))
                Picker(selection: $draft.vlessXHTTPMode) {
                    Text("Auto").tag("auto")
                    Text(verbatim: "Packet Up").tag("packet-up")
                    Text(verbatim: "Stream Up").tag("stream-up")
                    Text(verbatim: "Stream One").tag("stream-one")
                } label: {
                    label("Mode", systemName: "gearshape.fill", tint: .gray)
                }
            default:
                EmptyView()
            }
        }
    }

    // MARK: - Security

    private var xraySecurityLayerSettings: some View {
        Section(draft.hasDetachedDownload ? String(localized: "TLS (Upload)") : String(localized: "TLS")) {
            Picker(selection: $draft.vlessSecurity) {
                Text("None").tag("none")
                Text("TLS").tag("tls")
                Text("Reality").tag("reality")
            } label: {
                label("Security", comment: "Security for VLESS protocol", systemName: "shield.lefthalf.filled", tint: .blue)
            }
            if draft.isVLESSTLS {
                tlsFields(sni: $draft.vlessTLSSNI, alpn: $draft.vlessTLSALPN, echEnabled: $draft.vlessTLSECHEnabled, echConfig: $draft.vlessTLSECHConfig, fingerprint: $draft.vlessFingerprint)
            }
            if draft.isVLESSReality {
                realityFields(sni: $draft.vlessRealitySNI, publicKey: $draft.vlessRealityPublicKey, shortId: $draft.vlessRealityShortId, fingerprint: $draft.vlessFingerprint)
            }
        }
    }

    @ViewBuilder
    private var securityLayerSettings: some View {
        switch draft.selectedProtocol {
        case .hysteria:
            Section("TLS") {
                sniField($draft.hysteriaSNI)
            }
        case .trojan:
            Section("TLS") {
                tlsFields(sni: $draft.trojanSNI, alpn: $draft.trojanALPN, echEnabled: $draft.trojanECHEnabled, echConfig: $draft.trojanECHConfig, fingerprint: $draft.trojanFingerprint)
            }
        case .anytls:
            Section("TLS") {
                tlsFields(sni: $draft.anytlsSNI, alpn: $draft.anytlsALPN, echEnabled: $draft.anytlsECHEnabled, echConfig: $draft.anytlsECHConfig, fingerprint: $draft.anytlsFingerprint)
            }
        case .rfc:
            Section("TLS") {
                Picker(selection: $draft.rfcSecurity) {
                    Text("None").tag("none")
                    Text("TLS").tag("tls")
                } label: {
                    label("Security", comment: "Security for RFC protocol", systemName: "shield.lefthalf.filled", tint: .blue)
                }
                if draft.isRFCTLS {
                    tlsFields(sni: $draft.rfcSNI, alpn: $draft.rfcALPN, echEnabled: $draft.rfcECHEnabled, echConfig: $draft.rfcECHConfig, fingerprint: $draft.rfcFingerprint)
                }
            }
        default:
            EmptyView()
        }
    }

    // MARK: - More

    @ViewBuilder
    private var moreSettings: some View {
        if draft.isVLESS && draft.vlessTransport == "xhttp" {
            Section {
                Toggle(isOn: $draft.vlessXHTTPDownloadEnabled) {
                    label("Detached Download", systemName: "arrow.down.circle.fill", tint: .indigo)
                }
                if draft.vlessXHTTPDownloadEnabled {
                    field("Address", systemName: "server.rack", tint: .blue, text: $draft.vlessXHTTPDownloadAddress, prompt: Text("Address"))
                    field("Port", systemName: "123.rectangle", tint: .cyan, text: $draft.vlessXHTTPDownloadPort, prompt: Text("Port"))
                    field("Host", systemName: "network", tint: .blue, text: $draft.vlessXHTTPDownloadHost, prompt: Text("Host"))
                    field("Path", systemName: "point.topleft.down.to.point.bottomright.curvepath", tint: .blue, text: $draft.vlessXHTTPDownloadPath, prompt: Text(verbatim: "/"))
                }
            }
        }

        if draft.hasDetachedDownload {
            Section("TLS (Download)") {
                Picker(selection: $draft.vlessXHTTPDownloadSecurity) {
                    Text("None").tag("none")
                    Text("TLS").tag("tls")
                    Text("Reality").tag("reality")
                } label: {
                    label("Security", systemName: "shield.lefthalf.filled", tint: .blue)
                }
                switch draft.vlessXHTTPDownloadSecurity {
                case "tls":
                    sniField($draft.vlessXHTTPDownloadTLSSNI)
                    alpnField($draft.vlessXHTTPDownloadTLSALPN)
                    fingerprintPicker($draft.vlessXHTTPDownloadFingerprint)
                case "reality":
                    realityFields(sni: $draft.vlessXHTTPDownloadRealitySNI, publicKey: $draft.vlessXHTTPDownloadRealityPublicKey, shortId: $draft.vlessXHTTPDownloadRealityShortId, fingerprint: $draft.vlessXHTTPDownloadFingerprint)
                default:
                    EmptyView()
                }
            }
        }

        if draft.isTsumux {
            Section {
                Toggle(isOn: $draft.sudokuHTTPHT) {
                    label("HTTPHT", comment: "HTTPHT for Sudoku protocol Tsumux feature", systemName: "theatermasks.fill", tint: .purple)
                }
                if draft.sudokuHTTPHT {
                    field("Host", systemName: "network", tint: .blue, text: $draft.sudokuHTTPHTHost, prompt: Text(verbatim: "http://server"))
                }
            }
        } else if draft.isSudoku {
            Section {
                Toggle(isOn: $draft.sudokuHTTPMaskEnabled) {
                    label("HTTP Mask", comment: "HTTP Mask for Sudoku protocol", systemName: "theatermasks.fill", tint: .purple)
                }
                if draft.sudokuHTTPMaskEnabled {
                    Picker(selection: $draft.sudokuHTTPMaskMode) {
                        ForEach(SudokuHTTPMaskMode.allCases, id: \.self) { mode in
                            Text(mode.displayName).tag(mode)
                        }
                    } label: {
                        label("Mode", systemName: "gearshape.fill", tint: .gray)
                    }
                    Toggle(isOn: $draft.sudokuHTTPMaskTLS) {
                        label("TLS", systemName: "lock.fill", tint: .blue)
                    }
                    field("Host", systemName: "network", tint: .blue, text: $draft.sudokuHTTPMaskHost, prompt: Text("Host"))
                    field("Path Root", comment: "Path Root for Sudoku protocol HTTP Mask feature", systemName: "point.topleft.down.to.point.bottomright.curvepath", tint: .blue, text: $draft.sudokuHTTPMaskPathRoot, prompt: Text("Path Root"))
                }
            }
        }
    }

    // MARK: - Rows

    private func label(_ title: String.LocalizationValue, comment: StaticString? = nil, systemName: String, tint: Color) -> some View {
        TextWithColorfulIcon(title: title, comment: comment, systemName: systemName, foregroundStyle: .white, backgroundStyle: tint.gradient)
    }

    private func field(_ title: String.LocalizationValue, comment: StaticString? = nil, systemName: String, tint: Color, text: Binding<String>, prompt: Text) -> some View {
        TextField(text: text, prompt: prompt) {
            label(title, comment: comment, systemName: systemName, tint: tint)
        }
        .autocorrectionDisabled()
    }

    private func sniField(_ text: Binding<String>) -> some View {
        field("SNI", systemName: "network", tint: .blue, text: text, prompt: Text("SNI"))
    }

    private func alpnField(_ text: Binding<String>) -> some View {
        field("ALPN", systemName: "list.bullet", tint: .blue, text: text, prompt: Text(verbatim: "h2,http/1.1"))
    }

    private func fingerprintPicker(_ selection: Binding<TLSFingerprint>) -> some View {
        Picker(selection: selection) {
            ForEach(TLSFingerprint.allCases, id: \.self) { fingerprint in
                Text(fingerprint.displayName).tag(fingerprint)
            }
        } label: {
            label("Fingerprint", systemName: "hand.raised.fingers.spread.fill", tint: .orange)
        }
    }

    @ViewBuilder
    private func tlsFields(sni: Binding<String>, alpn: Binding<String>, echEnabled: Binding<Bool>, echConfig: Binding<String>, fingerprint: Binding<TLSFingerprint>) -> some View {
        sniField(sni)
        alpnField(alpn)
        Toggle(isOn: echEnabled) {
            label("Enable ECH", systemName: "lock.fill", tint: .green)
        }
        if echEnabled.wrappedValue {
            field("ECH Config", systemName: "doc.text.fill", tint: .green, text: echConfig, prompt: Text(verbatim: "Base64"))
        }
        fingerprintPicker(fingerprint)
    }

    @ViewBuilder
    private func realityFields(sni: Binding<String>, publicKey: Binding<String>, shortId: Binding<String>, fingerprint: Binding<TLSFingerprint>) -> some View {
        sniField(sni)
        field("Public Key", comment: "Public Key for Reality security layer", systemName: "key.horizontal.fill", tint: .green, text: publicKey, prompt: Text("Public Key"))
        field("Short ID", comment: "Short ID for Reality security layer", systemName: "person.crop.square.filled.and.at.rectangle.fill", tint: .green, text: shortId, prompt: Text("Short ID"))
        fingerprintPicker(fingerprint)
    }

    // MARK: - Draft

    private func loadInitial() {
        guard let configuration else { return }
        draft = ProxyDraft(configuration)
    }

    private func save() {
        guard let configuration = draft.configuration(replacing: configuration) else { return }
        onSave(configuration)
        dismiss()
    }
}
