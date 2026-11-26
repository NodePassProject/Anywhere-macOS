//
//  TunnelView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private struct TunnelScopeDraft: Equatable {
    var includeAllNetworks = AWCore.getTunnelIncludeAllNetworks()
    var excludeLocalNetworks = AWCore.getTunnelExcludeLocalNetworks()
    var excludeAPNs = AWCore.getTunnelExcludeAPNs()
    var excludeCellularServices = AWCore.getTunnelExcludeCellularServices()
    var excludeDeviceCommunication = AWCore.getTunnelExcludeDeviceCommunication()

    func store() {
        AWCore.setTunnelIncludeAllNetworks(includeAllNetworks)
        AWCore.setTunnelExcludeLocalNetworks(excludeLocalNetworks)
        AWCore.setTunnelExcludeAPNs(excludeAPNs)
        AWCore.setTunnelExcludeCellularServices(excludeCellularServices)
        AWCore.setTunnelExcludeDeviceCommunication(excludeDeviceCommunication)
    }
}

private struct RouteDraft: Identifiable, Equatable {
    let id = UUID()
    var value: String
}

private struct DomainSuffixDraft: Identifiable, Equatable {
    let id = UUID()
    var value: String
}

private struct DNSDraft: Equatable {
    var subscriptionMode = AWCore.getSubscriptionDNSMode()
    var subscriptionUDP = AWCore.getSubscriptionDNSUDPServer()
    var subscriptionDoH = AWCore.getSubscriptionDNSDoHURL()
    var proxyMode = AWCore.getProxyDNSMode()
    var proxyUDP = AWCore.getProxyDNSUDPServer()
    var proxyDoH = AWCore.getProxyDNSDoHURL()
    var echMode = AWCore.getECHDNSMode()
    var echUDP = AWCore.getECHDNSUDPServer()
    var echDoH = AWCore.getECHDNSDoHURL()
    var localRequestMode = AWCore.getLocalRequestDNSMode()
    var localRequestUDP = AWCore.getLocalRequestDNSUDPServer()
    var localRequestDoH = AWCore.getLocalRequestDNSDoHURL()
    var fallbackMode = AWCore.getFallbackDNSMode()
    var fallbackServer = AWCore.getFallbackDNSServer()

    var normalized: DNSDraft {
        var draft = self
        draft.subscriptionUDP = Self.normalized(subscriptionUDP, empty: DNSUpstream.defaultUDPServer)
        draft.subscriptionDoH = Self.normalized(subscriptionDoH, empty: DNSUpstream.defaultDoHURL)
        draft.proxyUDP = Self.normalized(proxyUDP, empty: DNSUpstream.defaultUDPServer)
        draft.proxyDoH = Self.normalized(proxyDoH, empty: DNSUpstream.defaultDoHURL)
        draft.echUDP = Self.normalized(echUDP, empty: DNSUpstream.defaultUDPServer)
        draft.echDoH = Self.normalized(echDoH, empty: DNSUpstream.defaultDoHURL)
        draft.localRequestUDP = Self.normalized(localRequestUDP, empty: DNSUpstream.defaultUDPServer)
        draft.localRequestDoH = Self.normalized(localRequestDoH, empty: DNSUpstream.defaultDoHURL)
        draft.fallbackServer = Self.normalized(fallbackServer, empty: DNSUpstream.defaultUDPServer)
        return draft
    }

    func store() {
        AWCore.setSubscriptionDNSMode(subscriptionMode)
        AWCore.setSubscriptionDNSUDPServer(subscriptionUDP)
        AWCore.setSubscriptionDNSDoHURL(subscriptionDoH)
        AWCore.setProxyDNSMode(proxyMode)
        AWCore.setProxyDNSUDPServer(proxyUDP)
        AWCore.setProxyDNSDoHURL(proxyDoH)
        AWCore.setECHDNSMode(echMode)
        AWCore.setECHDNSUDPServer(echUDP)
        AWCore.setECHDNSDoHURL(echDoH)
        AWCore.setLocalRequestDNSMode(localRequestMode)
        AWCore.setLocalRequestDNSUDPServer(localRequestUDP)
        AWCore.setLocalRequestDNSDoHURL(localRequestDoH)
        AWCore.setFallbackDNSMode(fallbackMode)
        AWCore.setFallbackDNSServer(fallbackServer)
    }

    private static func normalized(_ value: String, empty fallback: String) -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? fallback : trimmed
    }
}

private struct HostMappingDraft: Identifiable, Equatable {
    let id = UUID()
    var host: String
    var address: String

    init(_ mapping: HostMapping) {
        host = mapping.host
        address = mapping.address
    }

    init() {
        host = ""
        address = ""
    }

    var trimmed: HostMapping {
        HostMapping(
            host: host.trimmingCharacters(in: .whitespacesAndNewlines),
            address: address.trimmingCharacters(in: .whitespacesAndNewlines)
        )
    }

    var isBlank: Bool {
        let mapping = trimmed
        return mapping.host.isEmpty && mapping.address.isEmpty
    }
}

private enum TunnelPane: CaseIterable, Identifiable {
    case general
    case scope
    case syntheticAddressing
    case dns

    var id: Self { self }

    var title: String.LocalizationValue {
        switch self {
        case .general: "Tunnel"
        case .scope: "Tunnel Scope"
        case .syntheticAddressing: "Synthetic Addressing"
        case .dns: "DNS"
        }
    }

    var symbol: String {
        switch self {
        case .general: "hammer.fill"
        case .scope: "scope"
        case .syntheticAddressing: "envelope.front"
        case .dns: "rectangle.and.text.magnifyingglass"
        }
    }

    var tint: Color {
        switch self {
        case .general: .gray
        case .scope, .syntheticAddressing, .dns: .blue
        }
    }
}

struct TunnelView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations

    @State private var selectedPane = TunnelPane.general

    @State private var proxyModeDraft = AWCore.getProxyMode()
    @State private var scopeDraft = TunnelScopeDraft()
    @State private var includedRouteDrafts: [RouteDraft] = []
    @State private var excludedRouteDrafts: [RouteDraft] = []
    @State private var suffixDrafts: [DomainSuffixDraft] = []
    @State private var dnsDraft = DNSDraft()
    @State private var hostMappingDrafts: [HostMappingDraft] = []
    
    @State private var showingGatewayModeConflictAlert = false

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(TunnelPane.allCases, selection: $selectedPane) { pane in
                TextWithColorfulIcon(title: pane.title, systemName: pane.symbol, foregroundStyle: .white, backgroundStyle: pane.tint.gradient)
            }
            .sheetSplitViewSidebarWidth()
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                switch selectedPane {
                case .general:
                    generalSections
                case .scope:
                    scopeSections
                case .syntheticAddressing:
                    syntheticAddressingSections
                case .dns:
                    dnsSections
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
                        if scopeDraft.includeAllNetworks && AWCore.getGatewayModeEnabled() {
                            scopeDraft.includeAllNetworks = false
                            showingGatewayModeConflictAlert = true
                            return
                        }
                        save()
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .onAppear { loadInitial() }
            .alert("Include All Networks", isPresented: $showingGatewayModeConflictAlert) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("Gateway mode and Include All Networks can't be turned on at the same time.")
            }
        }
        .sheetSplitViewFrame()
    }

    private var includeAllNetworks: Binding<Bool> {
        Binding {
            scopeDraft.includeAllNetworks
        } set: { enabled in
            if enabled && AWCore.getGatewayModeEnabled() {
                showingGatewayModeConflictAlert = true
            } else {
                scopeDraft.includeAllNetworks = enabled
            }
        }
    }

    private var generalSections: some View {
        Section {
            Picker(selection: $proxyModeDraft) {
                ForEach(ProxyMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            } label: {
                TextWithColorfulIcon(title: "Mode", systemName: "gearshape.2.fill", foregroundStyle: .white, backgroundStyle: Color.purple.gradient)
            }
        } footer: {
            if let summary = proxyModeDraft.summary {
                Text(summary)
            }
        }
    }

    @ViewBuilder
    private var scopeSections: some View {
        Section {
            Toggle("Include All Networks", isOn: includeAllNetworks)
        }
        Section {
            Toggle("Exclude Local Networks", isOn: $scopeDraft.excludeLocalNetworks)
            Toggle("Exclude APNs", isOn: $scopeDraft.excludeAPNs)
            Toggle("Exclude Cellular Services", isOn: $scopeDraft.excludeCellularServices)
            Toggle("Exclude Device Communication", isOn: $scopeDraft.excludeDeviceCommunication)
        }
        .disabled(!scopeDraft.includeAllNetworks)
        Section("Included Routes") {
            DraftTable($includedRouteDrafts, value: \.value, prompt: "198.51.100.0/24", emptyText: "No included routes") {
                RouteDraft(value: "")
            } accessory: { draft in
                routeWarning(draft.wrappedValue.value)
            }
        }
        Section("Excluded Routes") {
            DraftTable($excludedRouteDrafts, value: \.value, prompt: "198.51.100.0/24", emptyText: "No excluded routes") {
                RouteDraft(value: "")
            } accessory: { draft in
                routeWarning(draft.wrappedValue.value)
            }
        }
    }

    private var syntheticAddressingSections: some View {
        Section("Excluded Domain Suffixes") {
            DraftTable($suffixDrafts, value: \.value, prompt: "example.com", emptyText: "No excluded domain suffixes") {
                DomainSuffixDraft(value: "")
            } accessory: { draft in
                domainSuffixWarning(draft.wrappedValue.value)
            }
        }
    }

    @ViewBuilder
    private func routeWarning(_ value: String) -> some View {
        let route = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if !route.isEmpty && IPRoute(route) == nil {
            InputWarningButton(title: "Invalid Route", message: "Enter a valid route.")
        }
    }

    @ViewBuilder
    private func domainSuffixWarning(_ value: String) -> some View {
        let suffix = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if !suffix.isEmpty && DNSName.normalizedDomainSuffix(suffix) == nil {
            InputWarningButton(title: "Invalid Domain Suffix", message: "Enter a valid domain suffix.")
        }
    }

    @ViewBuilder
    private var dnsSections: some View {
        Section("Host Mappings") {
            HostMappingTable(mappings: $hostMappingDrafts)
        }
        Section("Subscriptions") {
            resolverRows(mode: $dnsDraft.subscriptionMode, udp: $dnsDraft.subscriptionUDP, doh: $dnsDraft.subscriptionDoH)
        }
        Section("Proxies") {
            resolverRows(mode: $dnsDraft.proxyMode, udp: $dnsDraft.proxyUDP, doh: $dnsDraft.proxyDoH)
        }
        Section("ECH") {
            resolverRows(mode: $dnsDraft.echMode, udp: $dnsDraft.echUDP, doh: $dnsDraft.echDoH)
        }
        Section("Local Requests") {
            resolverRows(mode: $dnsDraft.localRequestMode, udp: $dnsDraft.localRequestUDP, doh: $dnsDraft.localRequestDoH)
        }
        Section("Fallback") {
            Picker("Resolver", selection: $dnsDraft.fallbackMode) {
                ForEach(FallbackDNSMode.allCases, id: \.self) { mode in
                    Text(mode.title).tag(mode)
                }
            }
            switch dnsDraft.fallbackMode {
            case .default:
                EmptyView()
            case .udp:
                udpField($dnsDraft.fallbackServer)
            }
        }
    }

    @ViewBuilder
    private func resolverRows(mode: Binding<DNSMode>, udp: Binding<String>, doh: Binding<String>) -> some View {
        Picker("Resolver", selection: mode) {
            ForEach(DNSMode.allCases, id: \.self) { mode in
                Text(mode.title).tag(mode)
            }
        }
        switch mode.wrappedValue {
        case .default:
            EmptyView()
        case .udp:
            udpField(udp)
        case .doh:
            dohField(doh)
        }
    }

    private func udpField(_ text: Binding<String>) -> some View {
        serverField("Server", text: text, prompt: DNSUpstream.defaultUDPServer) {
            DNSUpstream.parseUDP($0) != nil
        }
    }

    private func dohField(_ text: Binding<String>) -> some View {
        serverField("URL", text: text, prompt: DNSUpstream.defaultDoHURL) {
            DNSUpstream.parseDoH($0) != nil
        }
    }

    private func serverField(_ title: LocalizedStringKey, text: Binding<String>, prompt: String, isValid: (String) -> Bool) -> some View {
        let value = text.wrappedValue.trimmingCharacters(in: .whitespacesAndNewlines)
        return TextField(text: text, prompt: Text(verbatim: prompt)) {
            HStack(spacing: 6) {
                Text(title)
                if !value.isEmpty && !isValid(value) {
                    InputWarningButton(title: "Invalid DNS Server", message: "Enter a valid DNS server.")
                }
            }
        }
        .autocorrectionDisabled()
    }

    private func loadInitial() {
        includedRouteDrafts = AWCore.getTunnelIncludedRoutes().map { RouteDraft(value: $0) }
        excludedRouteDrafts = AWCore.getTunnelExcludedRoutes().map { RouteDraft(value: $0) }
        suffixDrafts = AWCore.getSyntheticAddressExcludedDomainSuffixes().map { DomainSuffixDraft(value: $0) }
        hostMappingDrafts = HostMapping.load().map { HostMappingDraft($0) }
    }

    private func save() {
        let includedRoutes = Self.values(includedRouteDrafts.map(\.value))
        let excludedRoutes = Self.values(excludedRouteDrafts.map(\.value))
        let suffixes = Self.values(suffixDrafts.map(\.value))

        var settingsChanged = false
        if proxyModeDraft != AWCore.getProxyMode() {
            AWCore.setProxyMode(proxyModeDraft)
            settingsChanged = true
        }
        if includedRoutes != AWCore.getTunnelIncludedRoutes() {
            AWCore.setTunnelIncludedRoutes(includedRoutes)
            settingsChanged = true
        }
        if excludedRoutes != AWCore.getTunnelExcludedRoutes() {
            AWCore.setTunnelExcludedRoutes(excludedRoutes)
            settingsChanged = true
        }
        if suffixes != AWCore.getSyntheticAddressExcludedDomainSuffixes() {
            AWCore.setSyntheticAddressExcludedDomainSuffixes(suffixes)
            settingsChanged = true
        }
        let dns = dnsDraft.normalized
        if dns != DNSDraft() {
            dns.store()
            settingsChanged = true
        }
        let hostMappings = Self.mappings(hostMappingDrafts)
        if hostMappings != HostMapping.load() {
            HostMapping.store(hostMappings)
            DNSHosts.shared.invalidate()
            settingsChanged = true
        }
        if settingsChanged {
            AWNotificationCenter.post(.tunnelSettings)
        }

        if scopeDraft != TunnelScopeDraft() {
            scopeDraft.store()
            operations.tunnel.reconnect()
        }
    }

    private static func values(_ drafts: [String]) -> [String] {
        var seen = Set<String>()
        return drafts.compactMap { value in
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { return nil }
            return trimmed
        }
    }

    private static func mappings(_ drafts: [HostMappingDraft]) -> [HostMapping] {
        var seen = Set<HostMapping>()
        return drafts.compactMap { draft in
            let mapping = draft.trimmed
            guard !draft.isBlank, seen.insert(mapping).inserted else { return nil }
            return mapping
        }
    }
}

// MARK: - Host Mappings

private struct HostMappingTable: View {
    private enum Field: Hashable {
        case host(HostMappingDraft.ID)
        case address(HostMappingDraft.ID)

        var id: HostMappingDraft.ID {
            switch self {
            case .host(let id), .address(let id): id
            }
        }
    }

    @Binding var mappings: [HostMappingDraft]

    @State private var selection: HostMappingDraft.ID?
    @FocusState private var focusedField: Field?

    var body: some View {
        Table(mappings, selection: $selection) {
            TableColumn("Host") { mapping in
                TextField("Host", text: text(for: mapping.id, \.host), prompt: Text(verbatim: "example.com"))
                    .labelsHidden()
                    .autocorrectionDisabled()
                    .lineLimit(1)
                    .focused($focusedField, equals: .host(mapping.id))
                    .id(Field.host(mapping.id))
            }
            TableColumn("Address") { mapping in
                HStack(spacing: 6) {
                    TextField("Address", text: text(for: mapping.id, \.address), prompt: Text(verbatim: "192.0.2.1"))
                        .labelsHidden()
                        .autocorrectionDisabled()
                        .lineLimit(1)
                        .focused($focusedField, equals: .address(mapping.id))
                        .id(Field.address(mapping.id))
                    if !mapping.isBlank && !mapping.trimmed.isValid {
                        InputWarningButton(title: "Invalid Host Mapping", message: "Enter a valid host mapping.")
                    }
                }
            }
        }
        .tableColumnHeaders(.hidden)
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .onChange(of: selection) { _, selection in
            if let selection, focusedField?.id != selection { focusedField = .host(selection) }
        }
        .onChange(of: focusedField) { _, focusedField in
            selection = focusedField?.id
        }
        .overlay {
            if mappings.isEmpty {
                Text("No host mappings")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 72)
        .padding(.bottom, AddRemoveBar.height)
        .overlay(alignment: .bottom) {
            AddRemoveBar(
                isAddDisabled: focusedField != nil,
                isRemoveDisabled: selection == nil,
                add: addMapping,
                remove: removeSelectedMapping
            )
        }
    }

    private func text(for id: HostMappingDraft.ID, _ keyPath: WritableKeyPath<HostMappingDraft, String>) -> Binding<String> {
        Binding {
            mappings.first { $0.id == id }?[keyPath: keyPath] ?? ""
        } set: { newValue in
            guard let index = mappings.firstIndex(where: { $0.id == id }) else { return }
            mappings[index][keyPath: keyPath] = newValue
        }
    }

    private func addMapping() {
        let mapping = HostMappingDraft()
        mappings.append(mapping)
        focusedField = .host(mapping.id)
    }

    private func removeSelectedMapping() {
        guard let index = mappings.firstIndex(where: { $0.id == selection }) else { return }
        mappings.remove(at: index)
        selection = (mappings.indices.contains(index) ? mappings[index] : mappings.last)?.id
    }
}
