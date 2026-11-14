//
//  ReorderProxiesView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct ReorderView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(GroupStore.self) private var groupStore
    @Environment(SubscriptionStore.self) private var subscriptionStore

    private var ungroupedStandaloneConfigurations: [ProxyConfiguration] {
        let grouped = Set(groupStore.groups(of: .servers).flatMap(\.memberIds))
        return configurationStore.configurations.filter { $0.subscriptionId == nil && !grouped.contains($0.id) }
    }

    private var ungroupedChains: [ProxyChain] {
        let grouped = Set(groupStore.groups(of: .chains).flatMap(\.memberIds))
        return chainStore.chains.filter { !grouped.contains($0.id) }
    }

    var body: some View {
        List {
            let standalone = ungroupedStandaloneConfigurations
            if standalone.count > 1 {
                Section("Proxies") {
                    ForEach(standalone) { configuration in
                        row(configuration.name)
                    }
                    .onMove { source, destination in
                        operations.configurations.move(withIds: standalone.map(\.id), fromOffsets: source, toOffset: destination)
                    }
                }
            }

            let chains = ungroupedChains
            if chains.count > 1 {
                Section("Chains") {
                    ForEach(chains) { chain in
                        row(chain.name)
                    }
                    .onMove { source, destination in
                        operations.chains.move(withIds: chains.map(\.id), fromOffsets: source, toOffset: destination)
                    }
                }
            }

            let serverGroups = groupStore.groups(of: .servers)
            if serverGroups.count > 1 {
                Section("Server Groups") {
                    ForEach(serverGroups) { group in
                        row(group.name)
                    }
                    .onMove { source, destination in
                        operations.groups.move(.servers, fromOffsets: source, toOffset: destination)
                    }
                }
            }

            let chainGroups = groupStore.groups(of: .chains)
            if chainGroups.count > 1 {
                Section("Chain Groups") {
                    ForEach(chainGroups) { group in
                        row(group.name)
                    }
                    .onMove { source, destination in
                        operations.groups.move(.chains, fromOffsets: source, toOffset: destination)
                    }
                }
            }

            let subscriptions = subscriptionStore.subscriptions
            if subscriptions.count > 1 {
                Section("Subscriptions") {
                    ForEach(subscriptions) { subscription in
                        row(subscription.name)
                    }
                    .onMove { source, destination in
                        operations.subscriptions.move(fromOffsets: source, toOffset: destination)
                    }
                }
            }
        }
        .listStyle(.inset)
        .frame(width: 460, height: 480)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    private func row(_ name: String) -> some View {
        Text(name)
            .lineLimit(1)
    }
}
