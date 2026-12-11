//
//  ToolboxView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/12/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct ToolboxView: View {
    @Environment(\.openWindow) private var openWindow
    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(MITMRuleSetStore.self) private var mitmRuleSetStore
    @Environment(ModuleStore.self) private var moduleStore
    @Environment(CertificateStore.self) private var certificateStore
    @Environment(Operations.self) private var operations
    @Environment(WiFiNetworkMonitor.self) private var wifiNetworkMonitor
    @Environment(LicenseController.self) private var license

    @State private var coreStatus = CoreStatus()
    @State private var presentedTool = UserDefaults.standard.string(forKey: "initialTool").flatMap(Tool.init(rawValue:))

    private static let columns = [GridItem(.adaptive(minimum: 196, maximum: 280), spacing: 10)]
    private static let maxContentWidth: CGFloat = 920

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                ForEach(ToolSection.allCases) { section in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(section.title)
                            .font(.headline)
                            .foregroundStyle(.secondary)
                            .padding(.leading, 4)

                        LazyVGrid(columns: Self.columns, alignment: .leading, spacing: 10) {
                            ForEach(section.tools) { tool in
                                ToolCard(
                                    tool: tool,
                                    status: status(for: tool),
                                    action: action(for: tool)
                                )
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: Self.maxContentWidth, alignment: .leading)
            .padding(.top, 8)
            .padding(.bottom, 28)
            .padding(.horizontal, FloatingPageSwitcher.Metrics.contentInset)
            .frame(maxWidth: .infinity)
        }
        .scrollIndicators(.never)
        .onAppear {
            coreStatus = CoreStatus()
            if let tool = presentedTool, let windowID = Self.windowID(for: tool) {
                presentedTool = nil
                openWindow(id: windowID)
            } else if presentedTool == .license {
                presentedTool = nil
                license.present()
            }
        }
        .task {
            for await _ in AWNotificationCenter.observe([.tunnelSettings]) {
                coreStatus = CoreStatus()
            }
        }
        .onChange(of: controlActiveState) { _, state in
            if state == .key { coreStatus = CoreStatus() }
        }
        .sheet(item: $presentedTool) {
            coreStatus = CoreStatus()
        } content: { tool in
            sheet(for: tool)
        }
    }

    // MARK: - Destinations

    private static func windowID(for tool: Tool) -> String? {
        switch tool {
        case .gateway: GatewayUtilityView.windowID
        case .energy, .data, .personalization, .tunnel, .purify, .routing, .mitm, .modules, .certificates, .scenes, .diagnosis, .license, .about: nil
        }
    }

    private func action(for tool: Tool) -> () -> Void {
        if let windowID = Self.windowID(for: tool) {
            { openWindow(id: windowID) }
        } else if tool == .license {
            { license.present() }
        } else {
            { presentedTool = tool }
        }
    }

    @ViewBuilder
    private func sheet(for tool: Tool) -> some View {
        switch tool {
        case .energy:
            EnergyView()
        case .data:
            DataView()
        case .personalization:
            PersonalizationView()
        case .tunnel:
            TunnelView()
        case .purify:
            PurifyView()
        case .routing:
            RoutingView()
        case .mitm:
            MITMView()
        case .modules:
            ModulesView()
        case .certificates:
            CertificatesView()
                .environment(operations)
                .environment(certificateStore)
        case .scenes:
            ScenesView()
        case .diagnosis:
            DiagnosisView()
        case .about:
            AboutView()
        case .gateway, .license:
            EmptyView()
        }
    }

    // MARK: - Status

    private func status(for tool: Tool) -> ToolStatus? {
        switch tool {
        case .data:
            return coreStatus.iCloudSyncEnabled
                ? ToolStatus(String(localized: "iCloud Sync On"), .on)
                : ToolStatus(String(localized: "iCloud Sync Off"), .off)
        case .energy:
            return ToolStatus(coreStatus.powerMode.title, .neutral)
        case .mitm:
            guard mitmRuleSetStore.isEnabled else { return ToolStatus(String(localized: "Off"), .off) }
            let count = mitmRuleSetStore.ruleSets.count
            guard count > 0 else { return ToolStatus(String(localized: "On"), .on) }
            return ToolStatus(String(localized: "On · \(count) rule set(s)"), .on)
        case .modules:
            let count = moduleStore.modules.count
            return count > 0 ? ToolStatus(String(localized: "\(count) module(s)"), .neutral) : nil
        case .gateway:
            return coreStatus.gatewayEnabled
                ? ToolStatus(String(localized: "On"), .on)
                : ToolStatus(String(localized: "Off"), .off)
        case .certificates:
            if coreStatus.allowInsecure { return ToolStatus(String(localized: "Allow Insecure On"), .warning) }
            let count = certificateStore.fingerprints.count
            return count > 0 ? ToolStatus(String(localized: "\(count) certificate(s)"), .neutral) : nil
        case .scenes:
            if coreStatus.ssidProxyModeCount > 0 && !wifiNetworkMonitor.isAccessGranted {
                return ToolStatus(String(localized: "Permission Required"), .attention)
            }
            return ToolStatus(coreStatus.proxyMode.title, .neutral)
        case .license:
            return license.isActivated
                ? ToolStatus(String(localized: "Activated"), .on)
                : ToolStatus(String(localized: "Not Activated"), .attention)
        case .about:
            return ToolStatus(Self.version, .neutral)
        case .personalization, .tunnel, .purify, .routing, .diagnosis:
            return nil
        }
    }

    private struct CoreStatus {
        var powerMode = AWCore.getPowerMode()
        var iCloudSyncEnabled = AWCore.getICloudSyncEnabled()
        var proxyMode = AWCore.getProxyMode()
        var gatewayEnabled = AWCore.getGatewayModeEnabled()
        var allowInsecure = AWCore.getAllowInsecure()
        var ssidProxyModeCount = AWCore.getSSIDProxyModes().count
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "Version \(version) (\(build))"
    }
}

// MARK: - Status

private struct ToolStatus: Equatable {
    enum Kind {
        case on
        case off
        case warning
        case attention
        case neutral
    }

    let text: String
    let kind: Kind

    init(_ text: String, _ kind: Kind) {
        self.text = text
        self.kind = kind
    }

    var color: Color {
        switch kind {
        case .on: .green
        case .off: .gray
        case .warning: .red
        case .attention: .yellow
        case .neutral: .accentColor
        }
    }
}

// MARK: - Card

private struct ToolCard: View {
    let tool: Tool
    let status: ToolStatus?
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppSettings.self) private var settings
    @State private var isHovered = false

    private static let cornerRadius: CGFloat = 24

    var body: some View {
        Button {
            action()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .top) {
                    icon
                    Spacer()
                }

                Text(tool.name)
                    .font(.headline)
                    .lineLimit(1)
                    .padding(.top, 14)
                Text(tool.summary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                    .padding(.top, 2)

                Spacer(minLength: 0)

                if let status {
                    statusLine(status)
                        .padding(.top, 10)
                        .transition(.opacity)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 156, alignment: .topLeading)
            .background { chrome }
            .contentShape(RoundedRectangle(cornerRadius: Self.cornerRadius))
        }
        .buttonStyle(ToolCardButtonStyle(lifts: isHovered))
        .onHover { hovering in
            isHovered = hovering
        }
        .animation(reduceMotion ? nil : .snappy(duration: 0.25), value: isHovered)
        .animation(.default, value: status)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tool.name)
        .accessibilityValue(String(status?.text ?? ""))
        .accessibilityHint(tool.summary)
    }

    private var icon: some View {
        Image(systemName: tool.symbol)
            .font(.system(size: 17, weight: .semibold))
            .foregroundStyle(tool.hasLightIcon ? tool.tint.gradient : Color.white.gradient)
            .frame(width: 38, height: 38)
            .background(
                tool.hasLightIcon ? Color.white.gradient : tool.tint.gradient,
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .shadow(color: tool.tint.opacity(0.2), radius: 4, y: 2)
    }

    private func statusLine(_ status: ToolStatus) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(status.color)
                .frame(width: 6, height: 6)
            Text(status.text)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .contentTransition(.numericText())
        }
    }

    private var chrome: some View {
        let shape = RoundedRectangle(cornerRadius: Self.cornerRadius)
        return shape
            .fill(settings.theme.statCardBackground(for: colorScheme))
            .overlay {
                RadialGradient(
                    colors: [tool.tint.opacity(isHovered ? 0.3 : 0), tool.tint.opacity(0)],
                    center: .topLeading,
                    startRadius: 0,
                    endRadius: 240
                )
                .clipShape(shape)
            }
            .overlay {
                shape.strokeBorder(tool.tint.opacity(isHovered ? 0.4 : 0), lineWidth: 1)
            }
    }
}

private struct ToolCardButtonStyle: ButtonStyle {
    let lifts: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : (lifts ? 1.02 : 1))
            .shadow(color: .black.opacity(lifts ? 0.12 : 0), radius: 12, y: 6)
            .animation(.snappy(duration: 0.2), value: configuration.isPressed)
    }
}
