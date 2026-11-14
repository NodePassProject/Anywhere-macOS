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
            let servers = ungroupedProxyItems
            if !servers.isEmpty {
                Menu {
                    itemPicker("Servers", items: servers)
                } label: {
                    Label("Servers", systemImage: "server.rack")
                }
            }
            let chains = chainItems
            if !chains.isEmpty {
                Menu {
                    itemPicker("Chains", items: chains)
                } label: {
                    Label("Chains", systemImage: "point.bottomleft.forward.to.point.topright.scurvepath.fill")
                }
            }
            let groups = groupMenus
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
            let subscriptions = subscriptionMenus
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

    // MARK: - Items

    private struct ItemMenu: Identifiable {
        let id: UUID
        let name: String
        let items: [PickerItem]
    }

    private var serverGroups: [ProxyGroup] {
        groupStore.groups(of: .servers)
    }

    private var ungroupedProxyItems: [PickerItem] {
        let grouped = Set(serverGroups.flatMap(\.memberIds))
        return configurationStore.configurations
            .filter { $0.subscriptionId == nil && !grouped.contains($0.id) }
            .map { PickerItem(id: $0.id, name: $0.name) }
    }

    private var chainItems: [PickerItem] {
        chainStore.chains.compactMap { chain in
            let proxies = chain.resolveProxies(from: configurationStore.configurations)
            guard proxies.count == chain.proxyIds.count, proxies.count >= 2 else { return nil }
            return PickerItem(id: chain.id, name: chain.name)
        }
    }

    private var groupMenus: [ItemMenu] {
        serverGroups.compactMap { group in
            let items = group.memberIds.compactMap { id in
                configurationStore.configurations
                    .first { $0.id == id }
                    .map { PickerItem(id: $0.id, name: $0.name) }
            }
            return items.isEmpty ? nil : ItemMenu(id: group.id, name: group.name, items: items)
        }
    }

    private var subscriptionMenus: [ItemMenu] {
        subscriptionStore.subscriptions.compactMap { subscription in
            let items = configurationStore.configurations
                .filter { $0.subscriptionId == subscription.id }
                .map { PickerItem(id: $0.id, name: $0.name) }
            return items.isEmpty ? nil : ItemMenu(id: subscription.id, name: subscription.name, items: items)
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
