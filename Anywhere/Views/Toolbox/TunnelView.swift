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

private enum TunnelPane: CaseIterable, Identifiable {
    case scope
    case syntheticAddressing

    var id: Self { self }

    var title: String.LocalizationValue {
        switch self {
        case .scope: "Tunnel Scope"
        case .syntheticAddressing: "Synthetic Addressing"
        }
    }

    var symbol: String {
        switch self {
        case .scope: "scope"
        case .syntheticAddressing: "envelope.front"
        }
    }
}

struct TunnelView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations

    @State private var selectedPane = TunnelPane.scope

    @State private var scopeDraft = TunnelScopeDraft()
    @State private var includedRouteDrafts: [RouteDraft] = []
    @State private var excludedRouteDrafts: [RouteDraft] = []
    @State private var suffixDrafts: [DomainSuffixDraft] = []

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(TunnelPane.allCases, selection: $selectedPane) { pane in
                TextWithColorfulIcon(title: pane.title, systemName: pane.symbol, foregroundStyle: .white, backgroundStyle: Color.blue.gradient)
            }
            .sheetSplitViewSidebarWidth()
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                switch selectedPane {
                case .scope:
                    scopeSections
                case .syntheticAddressing:
                    syntheticAddressingSections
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
    }

    @ViewBuilder
    private var scopeSections: some View {
        Section {
            Toggle("Include All Networks", isOn: $scopeDraft.includeAllNetworks)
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
            }
        }
        Section("Excluded Routes") {
            DraftTable($excludedRouteDrafts, value: \.value, prompt: "198.51.100.0/24", emptyText: "No excluded routes") {
                RouteDraft(value: "")
            }
        }
    }

    private var syntheticAddressingSections: some View {
        Section("Excluded Domain Suffixes") {
            DraftTable($suffixDrafts, value: \.value, prompt: "example.com", emptyText: "No excluded domain suffixes") {
                DomainSuffixDraft(value: "")
            }
        }
    }

    private func loadInitial() {
        includedRouteDrafts = AWCore.getTunnelIncludedRoutes().map { RouteDraft(value: $0) }
        excludedRouteDrafts = AWCore.getTunnelExcludedRoutes().map { RouteDraft(value: $0) }
        suffixDrafts = AWCore.getSyntheticAddressExcludedDomainSuffixes().map { DomainSuffixDraft(value: $0) }
    }

    private func save() {
        let includedRoutes = Self.values(includedRouteDrafts.map(\.value))
        let excludedRoutes = Self.values(excludedRouteDrafts.map(\.value))
        let suffixes = Self.values(suffixDrafts.map(\.value))

        var settingsChanged = false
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
}
