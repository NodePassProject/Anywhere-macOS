//
//  AssignmentMenuButton.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct AssignmentMenuButton: View {
    @Binding var selection: String?

    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(GroupStore.self) private var groupStore
    @Environment(SubscriptionStore.self) private var subscriptionStore

    var body: some View {
        Menu {
            Picker("Policies", selection: $selection) {
                Label("Default", systemImage: "diamond").tag(nil as String?)
                Label("PROXY", systemImage: "circle.grid.2x1.right.filled").tag("PROXY" as String?)
                Label("DIRECT", systemImage: "arrow.right").tag("DIRECT" as String?)
                Label("REJECT", systemImage: "slash.circle").tag("REJECT" as String?)
            }
            .pickerStyle(.inline)
            .labelsHidden()
            let catalog = AssignmentCatalog(
                configurationStore: configurationStore,
                chainStore: chainStore,
                groupStore: groupStore,
                subscriptionStore: subscriptionStore
            )
            let servers = catalog.ungroupedProxyItems
            if !servers.isEmpty {
                Menu {
                    itemPicker("Servers", items: servers)
                } label: {
                    Label("Servers", systemImage: "server.rack")
                }
            }
            let chains = catalog.chainItems
            if !chains.isEmpty {
                Menu {
                    itemPicker("Chains", items: chains)
                } label: {
                    Label("Chains", systemImage: "point.bottomleft.forward.to.point.topright.scurvepath.fill")
                }
            }
            let groups = catalog.groupMenus
            if !groups.isEmpty {
                Section("Groups") {
                    ForEach(groups) { group in
                        Menu {
                            itemPicker(group.name, items: group.items)
                        } label: {
                            Label(group.name, systemImage: "folder")
                        }
                    }
                }
            }
            let subscriptions = catalog.subscriptionMenus
            if !subscriptions.isEmpty {
                Section("Subscriptions") {
                    ForEach(subscriptions) { subscription in
                        Menu {
                            itemPicker(subscription.name, items: subscription.items)
                        } label: {
                            Label(subscription.name, systemImage: "globe")
                        }
                    }
                }
            }
        } label: {
            Text(title)
        }
        .menuStyle(.borderlessButton)
        .fixedSize()
    }

    private func itemPicker(_ title: String, items: [PickerItem]) -> some View {
        Picker(title, selection: $selection) {
            ForEach(items) { item in
                Text(item.name).tag(item.id.uuidString as String?)
            }
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }

    // MARK: - Title

    private var title: String {
        switch selection {
        case "PROXY": String(localized: "PROXY")
        case "DIRECT": String(localized: "DIRECT")
        case "REJECT": String(localized: "REJECT")
        case let id?:
            configurationStore.configurations.first { $0.id.uuidString == id }?.name
                ?? chainStore.chains.first { $0.id.uuidString == id }?.name
                ?? String(localized: "Default")
        case nil: String(localized: "Default")
        }
    }
}

struct AssignmentCatalog {
    let configurationStore: ConfigurationStore
    let chainStore: ChainStore
    let groupStore: GroupStore
    let subscriptionStore: SubscriptionStore

    struct ItemMenu: Identifiable {
        let id: UUID
        let name: String
        let items: [PickerItem]
    }

    private var serverGroups: [ProxyGroup] {
        groupStore.groups(of: .servers)
    }

    func contains(_ id: UUID) -> Bool {
        if let configuration = configurationStore.configurations.first(where: { $0.id == id }) {
            guard let subscription = configuration.subscriptionId else { return true }
            return subscriptionStore.subscriptions.contains { $0.id == subscription }
                || serverGroups.contains { $0.memberIds.contains(id) }
        }
        guard let chain = chainStore.chains.first(where: { $0.id == id }) else { return false }
        return chain.proxyIds.count >= 2
            && chain.resolveProxies(from: configurationStore.configurations).count == chain.proxyIds.count
    }

    var ungroupedProxyItems: [PickerItem] {
        let grouped = Set(serverGroups.flatMap(\.memberIds))
        return configurationStore.configurations
            .filter { $0.subscriptionId == nil && !grouped.contains($0.id) }
            .map { PickerItem(id: $0.id, name: $0.name) }
    }

    var chainItems: [PickerItem] {
        chainStore.chains.compactMap { chain in
            let proxies = chain.resolveProxies(from: configurationStore.configurations)
            guard proxies.count == chain.proxyIds.count, proxies.count >= 2 else { return nil }
            return PickerItem(id: chain.id, name: chain.name)
        }
    }

    var groupMenus: [ItemMenu] {
        let groups = serverGroups
        guard !groups.isEmpty else { return [] }
        var byID: [UUID: PickerItem] = [:]
        for configuration in configurationStore.configurations {
            byID[configuration.id] = PickerItem(id: configuration.id, name: configuration.name)
        }
        return groups.compactMap { group in
            let items = group.memberIds.compactMap { byID[$0] }
            return items.isEmpty ? nil : ItemMenu(id: group.id, name: group.name, items: items)
        }
    }

    var subscriptionMenus: [ItemMenu] {
        let subscriptions = subscriptionStore.subscriptions
        guard !subscriptions.isEmpty else { return [] }
        var bySubscription: [UUID: [PickerItem]] = [:]
        for configuration in configurationStore.configurations {
            guard let id = configuration.subscriptionId else { continue }
            bySubscription[id, default: []].append(PickerItem(id: configuration.id, name: configuration.name))
        }
        return subscriptions.compactMap { subscription in
            guard let items = bySubscription[subscription.id] else { return nil }
            return ItemMenu(id: subscription.id, name: subscription.name, items: items)
        }
    }
}

struct AssignmentLabel: View {
    let assignedConfigurationId: String?

    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(ChainStore.self) private var chainStore

    var body: some View {
        Text(title)
            .foregroundStyle(.secondary)
    }

    private var title: String {
        switch assignedConfigurationId {
        case "PROXY": String(localized: "PROXY")
        case "DIRECT": String(localized: "DIRECT")
        case "REJECT": String(localized: "REJECT")
        case let id?:
            configurationStore.configurations.first { $0.id.uuidString == id }?.name
                ?? chainStore.chains.first { $0.id.uuidString == id }?.name
                ?? String(localized: "Default")
        case nil: String(localized: "Default")
        }
    }
}
