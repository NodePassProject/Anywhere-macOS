//
//  GatewayUtilityView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/19/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private enum GatewayStatus {
    case off
    case standby
    case active

    var title: LocalizedStringKey {
        switch self {
        case .off: "Off"
        case .standby: "Not Connected"
        case .active: "On"
        }
    }

    var color: Color {
        switch self {
        case .off: .gray
        case .standby: .orange
        case .active: .green
        }
    }
}

struct GatewayUtilityView: View {
    static let windowID = "gateway-utility"

    @Environment(TunnelController.self) private var tunnel
    @Environment(MITMCertificateController.self) private var certificateController

    @State private var isEnabled = AWCore.getGatewayModeEnabled()
    @State private var isMITMProfileServerEnabled = AWCore.getGatewayMITMProfileServerEnabled()
    @State private var localAddresses: [String] = []
    @State private var showingScopeConflict = false
    @State private var devices: [TunnelRemoteDevice] = []
    @State private var deviceSettings: [String: GatewayDeviceSettings] = [:]
    @State private var configuredAddresses: Set<String> = []

    private static let controlsWidth: CGFloat = 292
    private static let spacing: CGFloat = 10
    private static let inset: CGFloat = 16
    private static let deviceColumns = [
        GridItem(.adaptive(minimum: 232, maximum: 400), spacing: spacing, alignment: .top)
    ]
    private static let profileURL = "http://\(TunnelAddress.gatewayDNS)"

    var body: some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: Self.spacing) {
                    PaneTitle("Gateway")
                    statusCard
                    addressCard
                    profileServerCard
                }
                .padding(.top, 4)
                .padding([.horizontal, .bottom], Self.inset)
            }
            .scrollClipDisabled()
            .frame(width: Self.controlsWidth)

            devicesPane
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .scrollIndicators(.never)
        .background {
            ThemeBackground()
                .ignoresSafeArea()
        }
        .toolbar(removing: .title)
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .frame(minWidth: 660, minHeight: 440)
        .animation(.smooth(duration: 0.3), value: status)
        .animation(.default, value: isMITMProfileServerEnabled)
        .animation(.default, value: deviceAddresses)
        .onAppear(perform: load)
        .task(id: tunnel.isTunnelActive) {
            while !Task.isCancelled {
                refreshLocalAddresses()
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

    // MARK: - Controls

    private var statusCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                Image(systemName: Tool.gateway.symbol)
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(Tool.gateway.tint.gradient)
                    .frame(width: 44, height: 44)
                    .background(Color.white.gradient, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    .shadow(color: Tool.gateway.tint.opacity(0.2), radius: 4, y: 2)
                Spacer()
                Toggle("Gateway Mode", isOn: gatewayMode)
                    .toggleStyle(.switch)
                    .controlSize(.large)
                    .labelsHidden()
            }

            Text("Gateway Mode")
                .font(.title3.weight(.semibold))
                .lineLimit(1)
                .padding(.top, 14)
            Text(Tool.gateway.summary)
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 2)

            HStack(spacing: 6) {
                Circle()
                    .fill(status.color)
                    .frame(width: 6, height: 6)
                Text(status.title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.top, 12)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: .rect(cornerRadius: 24))
    }

    private var addressCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            if localAddresses.isEmpty {
                CopyableValue(title: "Router", value: nil, isProminent: true)
            } else {
                ForEach(localAddresses, id: \.self) { address in
                    CopyableValue(title: "Router", value: address, isProminent: true)
                }
            }
            Divider()
            CopyableValue(title: "DNS", value: TunnelAddress.gatewayDNS, isProminent: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(GatewayCard())
    }

    private var profileServerCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("MITM Profile Server")
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
                Spacer(minLength: 8)
                Toggle("MITM Profile Server", isOn: profileServer)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                    .disabled(!isEnabled)
            }
            if isMITMProfileServerEnabled {
                CopyableValue(title: "Profile", value: Self.profileURL)
                CopyableValue(title: "Certificate", value: "\(Self.profileURL)/certificate")
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(GatewayCard())
    }

    // MARK: - Devices

    @ViewBuilder
    private var devicesPane: some View {
        let addresses = deviceAddresses
        if addresses.isEmpty {
            ContentUnavailableView("No Devices", systemImage: "laptopcomputer.and.iphone")
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: Self.spacing) {
                    HStack(spacing: 6) {
                        PaneTitle("Devices")
                        Text(verbatim: String(addresses.count))
                            .font(.caption.weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .background(.primary.opacity(0.08), in: .capsule)
                            .contentTransition(.numericText())
                    }
                    LazyVGrid(columns: Self.deviceColumns, alignment: .leading, spacing: Self.spacing) {
                        ForEach(addresses, id: \.self) { address in
                            DeviceCard(
                                address: address,
                                device: device(at: address),
                                settings: settingsBinding(for: address)
                            )
                            .contextMenu {
                                Button("Delete", role: .destructive) {
                                    deleteDevice(at: address)
                                }
                            }
                        }
                    }
                }
                .padding(.top, 4)
                .padding([.trailing, .bottom], Self.inset)
            }
        }
    }

    private var deviceAddresses: [String] {
        configuredAddresses.union(devices.map(\.address))
            .sorted { $0.compare($1, options: .numeric) == .orderedAscending }
    }

    private func device(at address: String) -> TunnelRemoteDevice? {
        devices.first { $0.address == address }
    }

    private func refreshDevices() async {
        var latest: [TunnelRemoteDevice] = []
        if tunnel.isTunnelActive {
            guard let response = await tunnel.send(.fetchRemoteDevices),
                  let payload = try? JSONDecoder().decode(RemoteDevicesResponse.self, from: response) else { return }
            latest = payload.devices
        }
        guard !Task.isCancelled, latest != devices else { return }
        devices = latest
    }

    private func deleteDevice(at address: String) {
        deviceSettings[address] = nil
        configuredAddresses.remove(address)
        devices.removeAll { $0.address == address }
        storeDeviceSettings()
        guard tunnel.isTunnelActive else { return }
        Task {
            guard let response = await tunnel.send(.removeRemoteDevice(address)),
                  let payload = try? JSONDecoder().decode(RemoteDevicesResponse.self, from: response) else { return }
            devices = payload.devices
        }
    }

    // MARK: - Settings

    private var status: GatewayStatus {
        guard isEnabled else { return .off }
        return tunnel.isTunnelActive ? .active : .standby
    }

    private var gatewayMode: Binding<Bool> {
        Binding {
            isEnabled
        } set: { enabled in
            if enabled && AWCore.getTunnelIncludeAllNetworks() {
                showingScopeConflict = true
            } else {
                isEnabled = enabled
                AWCore.setGatewayModeEnabled(enabled)
                AWNotificationCenter.post(.tunnelSettings)
            }
        }
    }

    private var profileServer: Binding<Bool> {
        Binding {
            isMITMProfileServerEnabled
        } set: { enabled in
            if enabled {
                try? certificateController.ensureCA()
            }
            isMITMProfileServerEnabled = enabled
            AWCore.setGatewayMITMProfileServerEnabled(enabled)
            AWNotificationCenter.post(.tunnelSettings)
        }
    }

    private func settingsBinding(for address: String) -> Binding<GatewayDeviceSettings> {
        Binding {
            deviceSettings[address] ?? GatewayDeviceSettings(address: address)
        } set: { settings in
            deviceSettings[address] = settings
            configuredAddresses.insert(address)
            storeDeviceSettings()
        }
    }

    private func storeDeviceSettings() {
        let stored = deviceSettings.values
            .filter { !$0.isDefault }
            .sorted { $0.address.compare($1.address, options: .numeric) == .orderedAscending }
        guard stored != AWCore.getGatewayDeviceSettings() else { return }
        AWCore.setGatewayDeviceSettings(stored)
        AWNotificationCenter.post(.tunnelSettings)
    }

    private func load() {
        isEnabled = AWCore.getGatewayModeEnabled()
        isMITMProfileServerEnabled = AWCore.getGatewayMITMProfileServerEnabled()
        let stored = AWCore.getGatewayDeviceSettings()
        deviceSettings = Dictionary(stored.map { ($0.address, $0) }, uniquingKeysWith: { first, _ in first })
        configuredAddresses = Set(stored.map(\.address))
        refreshLocalAddresses()
    }

    private func refreshLocalAddresses() {
        let addresses = Self.localNetworkAddresses()
        if addresses != localAddresses {
            localAddresses = addresses
        }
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
}

// MARK: - Device card

private struct DeviceCard: View {
    let address: String
    let device: TunnelRemoteDevice?
    @Binding var settings: GatewayDeviceSettings

    private static let timeFormat = Date.FormatStyle.dateTime.hour().minute().second()

    private var isActive: Bool {
        (device?.connectionCount ?? 0) > 0
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header

            HStack(alignment: .top, spacing: 12) {
                traffic("Upload", systemImage: "arrow.up", bytes: device?.bytesOut)
                traffic("Download", systemImage: "arrow.down", bytes: device?.bytesIn)
            }

            VStack(spacing: 8) {
                row("Connections") {
                    Text(verbatim: device.map { String($0.connectionCount) } ?? "—")
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                }
                row("Last Active") {
                    lastActive
                        .foregroundStyle(.secondary)
                }
                .help(firstSeen)

                Divider()

                row("Mode") {
                    Picker("Mode", selection: $settings.proxyMode) {
                        Text("Default").tag(ProxyMode?.none)
                        ForEach(ProxyMode.allCases, id: \.self) { mode in
                            Text(mode.title).tag(ProxyMode?.some(mode))
                        }
                    }
                    .pickerStyle(.menu)
                    .controlSize(.small)
                    .labelsHidden()
                    .fixedSize()
                }
                row("MITM") {
                    Toggle("MITM", isOn: $settings.mitmEnabled)
                        .toggleStyle(.switch)
                        .controlSize(.small)
                        .labelsHidden()
                }
                .help("Install and trust the Anywhere Root Certificate on this device to use MITM.")
            }
            .monospacedDigit()
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(GatewayCard())
        .animation(.default, value: device)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: "laptopcomputer.and.iphone")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Color.gray.gradient, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 1) {
                Text(verbatim: address)
                    .font(.headline)
                    .monospacedDigit()
                    .lineLimit(1)
                    .textSelection(.enabled)
                Text(verbatim: device?.hardwareAddress ?? "—")
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 4)
            if device != nil {
                Circle()
                    .fill(isActive ? Color.green : Color.gray.opacity(0.5))
                    .frame(width: 8, height: 8)
                    .shadow(color: .green.opacity(isActive ? 0.6 : 0), radius: 3)
            }
        }
        .opacity(device == nil ? 0.6 : 1)
    }

    @ViewBuilder
    private var lastActive: some View {
        if let device {
            if isActive {
                Text("Now")
            } else {
                Text(Date(timeIntervalSinceReferenceDate: device.lastActive), format: Self.timeFormat)
            }
        } else {
            Text(verbatim: "—")
        }
    }

    private var firstSeen: Text {
        guard let device else { return Text(verbatim: "") }
        let time = Date(timeIntervalSinceReferenceDate: device.firstSeen).formatted(Self.timeFormat)
        return Text(verbatim: "\(String(localized: "First Seen")) \(time)")
    }

    private func traffic(_ title: LocalizedStringKey, systemImage: String, bytes: Int64?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Label(title, systemImage: systemImage)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(verbatim: bytes.map { Formatting.formatBytes($0) } ?? "—")
                .font(.system(size: 17, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ title: LocalizedStringKey, @ViewBuilder value: () -> some View) -> some View {
        HStack {
            Text(title)
                .lineLimit(1)
            Spacer(minLength: 8)
            value()
        }
        .font(.callout)
    }
}

// MARK: - Components

private struct PaneTitle: View {
    private let title: LocalizedStringKey

    init(_ title: LocalizedStringKey) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(.headline)
            .foregroundStyle(.secondary)
            .padding(.leading, 4)
    }
}

private struct CopyableValue: View {
    let title: LocalizedStringKey
    let value: String?
    var isProminent = false

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(verbatim: value ?? "—")
                    .font(isProminent
                          ? .system(size: 20, weight: .semibold, design: .rounded)
                          : .system(size: 12, design: .monospaced))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .textSelection(.enabled)
            }
            Spacer(minLength: 0)
            if let value {
                CopyButton(value: value)
            }
        }
    }
}

private struct CopyButton: View {
    let value: String

    @State private var isCopied = false
    @State private var resetTask: Task<Void, Never>?

    var body: some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(value, forType: .string)
            isCopied = true
            resetTask?.cancel()
            resetTask = Task {
                try? await Task.sleep(for: .seconds(1.5))
                guard !Task.isCancelled else { return }
                isCopied = false
            }
        } label: {
            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isCopied ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 26, height: 26)
                .background(.primary.opacity(0.06), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .help("Copy")
        .accessibilityLabel("Copy")
    }
}

private struct GatewayCard: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppSettings.self) private var settings

    func body(content: Content) -> some View {
        content.background(
            settings.theme.statCardBackground(for: colorScheme),
            in: RoundedRectangle(cornerRadius: 24)
        )
    }
}
