//
//  MenuBarView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import SwiftUI
import AppKit
import NetworkExtension
import AnywhereCore
import AnywhereData

struct MenuBarLabel: View {
    @Environment(TunnelController.self) private var tunnel

    var body: some View {
        Image(tunnel.rawStatus == .connected ? "anywhere.fill" : "anywhere")
    }
}

struct MenuBarMenu: View {
    @Environment(Operations.self) private var operations
    @Environment(AppSettings.self) private var settings
    @Environment(TunnelController.self) private var tunnel
    @Environment(SystemExtensionActivator.self) private var activator
    @Environment(ProxySelection.self) private var selection
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(GroupStore.self) private var groupStore
    @Environment(SubscriptionStore.self) private var subscriptionStore
    @Environment(SoftwareUpdater.self) private var softwareUpdater
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        @Bindable var settings = settings

        Label {
            Text(activator.statusText(for: tunnel.status))
        } icon: {
            Image(nsImage: tunnel.rawStatus.menuIndicatorImage)
        }
        .labelStyle(.titleAndIcon)

        Button(toggleTitle) {
            tunnel.startError = nil
            operations.tunnel.toggle()
        }
        .disabled(isToggleDisabled)

        Divider()

        proxyMenu

        Divider()
        
        Toggle("Global Mode", isOn: $settings.isGlobalMode)
        
        Divider()

        Button("Open Anywhere") {
            openWindow(id: "main")
            NSApplication.shared.activate()
        }

        Button("Check for Updates…") {
            softwareUpdater.checkForUpdates()
        }
        .disabled(!softwareUpdater.canCheckForUpdates)

        Button("Quit Anywhere") {
            NSApplication.shared.terminate(nil)
        }
        .keyboardShortcut("q")
    }

    // MARK: - Connection

    private var toggleTitle: String {
        switch tunnel.rawStatus {
        case .connected, .connecting, .reasserting: String(localized: "Disconnect")
        case .disconnecting: String(localized: "Disconnecting")
        case .disconnected, .invalid: String(localized: "Connect")
        @unknown default: String(localized: "Connect")
        }
    }

    private var isToggleDisabled: Bool {
        guard tunnel.isManagerReady, configurationStore.hasConfigurations else { return true }
        return tunnel.rawStatus.isTransitioning
    }

    // MARK: - Proxies

    private var serverGroups: [ProxyGroup] { groupStore.groups(of: .servers) }
    private var chainGroups: [ProxyGroup] { groupStore.groups(of: .chains) }

    private var standaloneConfigurations: [ProxyConfiguration] {
        let grouped = Set(serverGroups.flatMap(\.memberIds))
        return configurationStore.configurations.filter { $0.subscriptionId == nil && !grouped.contains($0.id) }
    }

    private var ungroupedChains: [ProxyChain] {
        let grouped = Set(chainGroups.flatMap(\.memberIds))
        return chainStore.chains.filter { !grouped.contains($0.id) }
    }

    private func configurations(withIds ids: [UUID]) -> [ProxyConfiguration] {
        ids.compactMap { id in configurationStore.configurations.first { $0.id == id } }
    }

    private func chains(withIds ids: [UUID]) -> [ProxyChain] {
        ids.compactMap { id in chainStore.chains.first { $0.id == id } }
    }

    private var hasProxies: Bool {
        !configurationStore.configurations.isEmpty || !chainStore.chains.isEmpty
    }

    private var proxyMenu: some View {
        Menu {
            if !hasProxies {
                Text("No Proxies")
            }

            Section {
                ForEach(standaloneConfigurations) { configuration in
                    proxyToggle(configuration)
                }
            }

            ForEach(serverGroups) { group in
                Menu(group.name) {
                    ForEach(configurations(withIds: group.memberIds)) { configuration in
                        proxyToggle(configuration)
                    }
                }
            }

            ForEach(subscriptionStore.subscriptions) { subscription in
                Menu(subscription.name) {
                    ForEach(configurationStore.configurations(for: subscription)) { configuration in
                        proxyToggle(configuration)
                    }
                }
            }

            if !chainStore.chains.isEmpty {
                Section("Chains") {
                    ForEach(ungroupedChains) { chain in
                        chainToggle(chain)
                    }
                    ForEach(chainGroups) { group in
                        Menu(group.name) {
                            ForEach(chains(withIds: group.memberIds)) { chain in
                                chainToggle(chain)
                            }
                        }
                    }
                }
            }
        } label: {
            Label(
                selection.selectedConfiguration?.name ?? String(localized: "No Proxy Selected"),
                image: "anywhere.fill"
            )
        }
    }

    private func proxyToggle(_ configuration: ProxyConfiguration) -> some View {
        Toggle(configuration.name, isOn: Binding(
            get: { selection.selectedChainId == nil && selection.selectedConfiguration?.id == configuration.id },
            set: { isOn in
                guard isOn else { return }
                operations.selection.select(configuration)
            }
        ))
    }

    private func chainToggle(_ chain: ProxyChain) -> some View {
        Toggle(chain.name, isOn: Binding(
            get: { selection.selectedChainId == chain.id },
            set: { isOn in
                guard isOn else { return }
                operations.selection.selectChain(chain, configurations: configurationStore.configurations)
            }
        ))
        .disabled(chain.resolveComposite(from: configurationStore.configurations) == nil)
    }
}
