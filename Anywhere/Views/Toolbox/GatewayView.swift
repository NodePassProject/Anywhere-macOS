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
    case device(TunnelRemoteDevice.ID)
}

struct GatewayView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(TunnelController.self) private var tunnel

    @State private var selectedPane = GatewayPane.general

    @State private var isEnabled = AWCore.getGatewayModeEnabled()
    @State private var localAddresses: [String] = []
    @State private var showingScopeConflict = false
    @State private var devices: [TunnelRemoteDevice] = []

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(selection: $selectedPane) {
                TextWithColorfulIcon(title: "Gateway", systemName: Tool.gateway.symbol, foregroundStyle: Color.blue.gradient, backgroundStyle: Color.white.gradient)
                    .tag(GatewayPane.general)
                if !devices.isEmpty {
                    Section("Devices") {
                        ForEach(devices) { device in
                            HStack(spacing: 10) {
                                Image(systemName: "laptopcomputer.and.iphone")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(.white)
                                    .frame(width: 26, height: 26)
                                    .background(Color.gray.gradient, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                                Text(verbatim: device.address)
                                    .lineLimit(1)
                            }
                            .tag(GatewayPane.device(device.id))
                        }
                    }
                }
            }
            .sheetSplitViewSidebarWidth()
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                if let device = selectedDevice {
                    deviceSections(device)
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
    }

    @ViewBuilder
    private func deviceSections(_ device: TunnelRemoteDevice) -> some View {
        Section {
            LabeledContent("IP Address") {
                Text(verbatim: device.address)
                    .textSelection(.enabled)
            }
            LabeledContent("MAC Address") {
                Text(verbatim: device.hardwareAddress ?? "—")
                    .textSelection(.enabled)
            }
        }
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

    private var selectedDevice: TunnelRemoteDevice? {
        guard case .device(let id) = selectedPane else { return nil }
        return devices.first { $0.id == id }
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
        if case .device = selectedPane, selectedDevice == nil {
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
        guard isEnabled != AWCore.getGatewayModeEnabled() else { return }
        AWCore.setGatewayModeEnabled(isEnabled)
        AWNotificationCenter.post(.tunnelSettings)
    }
}
