//
//  GatewayView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/19/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private enum GatewayPane: Hashable {
    case general
    case device(String)
}

struct GatewayView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(TunnelController.self) private var tunnel
    @Environment(MITMCertificateController.self) private var certificateController

    @State private var selectedPane = GatewayPane.general

    @State private var isEnabled = AWCore.getGatewayModeEnabled()
    @State private var isMITMProfileServerEnabled = AWCore.getGatewayMITMProfileServerEnabled()
    @State private var localAddresses: [String] = []
    @State private var showingScopeConflict = false
    @State private var devices: [TunnelRemoteDevice] = []
    @State private var deviceSettingsDrafts: [String: GatewayDeviceSettings] = [:]
    @State private var configuredAddresses: [String] = []

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(selection: $selectedPane) {
                TextWithColorfulIcon(title: "Gateway", systemName: Tool.gateway.symbol, foregroundStyle: Color.blue.gradient, backgroundStyle: Color.white.gradient)
                    .tag(GatewayPane.general)
                if !deviceAddresses.isEmpty {
                    Section("Devices") {
                        ForEach(deviceAddresses, id: \.self) { address in
                            HStack(spacing: 10) {
                                Image(systemName: "laptopcomputer.and.iphone")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 26, height: 26)
                                    .background(Color.gray.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                Text(verbatim: address)
                                    .lineLimit(1)
                                    .foregroundStyle(device(at: address) == nil ? .secondary : .primary)
                            }
                            .tag(GatewayPane.device(address))
                        }
                    }
                }
            }
            .sheetSplitViewSidebarWidth()
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                if let address = selectedAddress {
                    deviceSections(address)
                } else {
                    generalSections
                }
            }
            .formStyle(.grouped)
            .sheetSplitViewDetailWidth()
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
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .onAppear { loadInitial() }
        }
        .sheetSplitViewFrame()
        .task {
            while !Task.isCancelled {
                await refreshDevices()
                try? await Task.sleep(for: .seconds(2))
            }
        }
        .alert("Gateway Mode", isPresented: $showingScopeConflict) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Gateway mode and Include All Networks can't be turned on at the same time.")
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var generalSections: some View {
        Section {
            Toggle(isOn: gatewayMode) {
                TextWithColorfulIcon(title: "Gateway Mode", systemName: Tool.gateway.symbol, foregroundStyle: Color.blue.gradient, backgroundStyle: Color.white.gradient)
            }
        }
        Section {
            LabeledContent("Router") {
                Text(verbatim: localAddresses.isEmpty ? "—" : localAddresses.joined(separator: ", "))
                    .textSelection(.enabled)
            }
            LabeledContent("DNS") {
                Text(verbatim: TunnelAddress.gatewayDNS)
                    .textSelection(.enabled)
            }
        }
        Section {
            Toggle("MITM Profile Server", isOn: $isMITMProfileServerEnabled)
                .disabled(!isEnabled)
            if isMITMProfileServerEnabled {
                LabeledContent("Profile") {
                    Text(verbatim: "http://\(TunnelAddress.gatewayDNS)")
                        .textSelection(.enabled)
                }
                LabeledContent("Certificate") {
                    Text(verbatim: "http://\(TunnelAddress.gatewayDNS)/certificate")
                        .textSelection(.enabled)
                }
            }
        } footer: {
            Text("Devices using this Mac as their gateway can open these addresses to install the Anywhere Root Certificate.")
        }
    }

    @ViewBuilder
    private func deviceSections(_ address: String) -> some View {
        let device = device(at: address)
        let settings = settingsBinding(for: address)
        Section {
            LabeledContent("IP Address") {
                Text(verbatim: address)
                    .textSelection(.enabled)
            }
            LabeledContent("MAC Address") {
                Text(verbatim: device?.hardwareAddress ?? "—")
                    .textSelection(.enabled)
            }
        }
        Section {
            Picker("Mode", selection: settings.proxyMode) {
                Text("Default").tag(ProxyMode?.none)
                ForEach(ProxyMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(ProxyMode?.some(mode))
                }
            }
            Toggle("MITM", isOn: settings.mitmEnabled)
        } footer: {
            Text("Install and trust the Anywhere Root Certificate on this device to use MITM.")
        }
        if let device {
            statisticsSections(device)
        }
    }

    @ViewBuilder
    private func statisticsSections(_ device: TunnelRemoteDevice) -> some View {
        Section {
            LabeledContent("Connections") {
                Text(verbatim: String(device.connectionCount))
            }
            LabeledContent("Upload") {
                Text(verbatim: Formatting.formatBytes(device.bytesOut))
            }
            LabeledContent("Download") {
                Text(verbatim: Formatting.formatBytes(device.bytesIn))
            }
        }
        .monospacedDigit()
        Section {
            LabeledContent("First Seen") {
                Text(Date(timeIntervalSinceReferenceDate: device.firstSeen), format: Self.timeFormat)
            }
            LabeledContent("Last Active") {
                if device.connectionCount > 0 {
                    Text("Now")
                } else {
                    Text(Date(timeIntervalSinceReferenceDate: device.lastActive), format: Self.timeFormat)
                }
            }
        }
        .monospacedDigit()
    }

    private static let timeFormat = Date.FormatStyle.dateTime.hour().minute().second()

    private var deviceAddresses: [String] {
        Set(devices.map(\.address)).union(configuredAddresses)
            .sorted { $0.compare($1, options: .numeric) == .orderedAscending }
    }

    private var selectedAddress: String? {
        guard case .device(let address) = selectedPane, deviceAddresses.contains(address) else { return nil }
        return address
    }

    private func device(at address: String) -> TunnelRemoteDevice? {
        devices.first { $0.address == address }
    }

    private func settingsBinding(for address: String) -> Binding<GatewayDeviceSettings> {
        Binding {
            deviceSettingsDrafts[address] ?? GatewayDeviceSettings(address: address)
        } set: { settings in
            deviceSettingsDrafts[address] = settings
        }
    }

    private func refreshDevices() async {
        var latest: [TunnelRemoteDevice] = []
        if tunnel.isTunnelActive {
            guard let response = await tunnel.send(.fetchRemoteDevices),
                  let payload = try? JSONDecoder().decode(RemoteDevicesResponse.self, from: response) else { return }
            latest = payload.devices.sorted { $0.address.compare($1.address, options: .numeric) == .orderedAscending }
        }
        guard !Task.isCancelled else { return }
        devices = latest
        if case .device = selectedPane, selectedAddress == nil {
            selectedPane = .general
        }
    }

    private var gatewayMode: Binding<Bool> {
        Binding {
            isEnabled
        } set: { enabled in
            if enabled && AWCore.getTunnelIncludeAllNetworks() {
                showingScopeConflict = true
            } else {
                isEnabled = enabled
            }
        }
    }

    private func loadInitial() {
        localAddresses = Self.localNetworkAddresses()
        let deviceSettings = AWCore.getGatewayDeviceSettings()
        deviceSettingsDrafts = Dictionary(deviceSettings.map { ($0.address, $0) }, uniquingKeysWith: { first, _ in first })
        configuredAddresses = deviceSettings.map(\.address)
    }

    private static func localNetworkAddresses() -> [String] {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0, let first else { return [] }
        defer { freeifaddrs(first) }
        var addresses: [String] = []
        for entry in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let flags = Int32(entry.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_BROADCAST != 0,
                  String(cString: entry.pointee.ifa_name).hasPrefix("en"),
                  let address = entry.pointee.ifa_addr, address.pointee.sa_family == sa_family_t(AF_INET) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let bytes = host.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
            addresses.append(String(decoding: bytes, as: UTF8.self))
        }
        return addresses
    }

    private func save() {
        let deviceSettings = deviceSettingsDrafts.values
            .filter { !$0.isDefault }
            .sorted { $0.address.compare($1.address, options: .numeric) == .orderedAscending }
        var settingsChanged = false
        if isEnabled != AWCore.getGatewayModeEnabled() {
            AWCore.setGatewayModeEnabled(isEnabled)
            settingsChanged = true
        }
        if isMITMProfileServerEnabled != AWCore.getGatewayMITMProfileServerEnabled() {
            if isMITMProfileServerEnabled {
                try? certificateController.ensureCA()
            }
            AWCore.setGatewayMITMProfileServerEnabled(isMITMProfileServerEnabled)
            settingsChanged = true
        }
        if deviceSettings != AWCore.getGatewayDeviceSettings() {
            AWCore.setGatewayDeviceSettings(deviceSettings)
            settingsChanged = true
        }
        if settingsChanged {
            AWNotificationCenter.post(.tunnelSettings)
        }
    }
}
