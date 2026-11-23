//
//  MenuBarController.swift
//  Anywhere
//
//  Created by NodePassProject on 11/15/26.
//

import SwiftUI
import AppKit
import NetworkExtension
import Observation
import AnywhereCore
import AnywhereData

final class MenuBarController: NSObject {
    private let container: AppContainer
    private let operations: Operations
    private let activator: SystemExtensionActivator

    private var statusItem: NSStatusItem?
    private var launchObserver: (any NSObjectProtocol)?

    private let statusMenuItem = NSMenuItem()
    private let toggleMenuItem = NSMenuItem()
    private let proxyMenuItem = NSMenuItem()
    private var latencyMenuItems: [NSMenuItem] = []

    init(container: AppContainer, operations: Operations, activator: SystemExtensionActivator) {
        self.container = container
        self.operations = operations
        self.activator = activator
        super.init()

        launchObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didFinishLaunchingNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.install() }
        }
    }

    // MARK: - Setup

    private func install() {
        if let launchObserver {
            NotificationCenter.default.removeObserver(launchObserver)
            self.launchObserver = nil
        }
        guard statusItem == nil else { return }

        let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.menu = makeMenu()
        self.statusItem = statusItem

        observeState()
        observeProxies()
        observeLatencies()
    }

    private func makeMenu() -> NSMenu {
        statusMenuItem.isEnabled = false

        toggleMenuItem.target = self
        toggleMenuItem.action = #selector(toggleConnection)

        proxyMenuItem.image = NSImage(named: "anywhere.fill")
        proxyMenuItem.submenu = Self.makeEmptyMenu()

        if #available(macOS 27.0, *) {
            statusMenuItem.preferredImageVisibility = .visible
            proxyMenuItem.preferredImageVisibility = .visible
        }

        let openItem = NSMenuItem(
            title: String(localized: "Open Anywhere"),
            action: #selector(openMainWindow),
            keyEquivalent: ""
        )
        openItem.target = self
        
        let gatewayUtilityItem = NSMenuItem(
            title: String(localized: "Gateway Utility"),
            action: #selector(openGatewayUtility),
            keyEquivalent: ""
        )
        gatewayUtilityItem.target = self

        let activityMonitorItem = NSMenuItem(
            title: String(localized: "Activity Monitor"),
            action: #selector(openActivityMonitor),
            keyEquivalent: ""
        )
        activityMonitorItem.target = self

        let quitItem = NSMenuItem(
            title: String(localized: "Quit Anywhere"),
            action: #selector(NSApplication.terminate(_:)),
            keyEquivalent: "q"
        )

        let menu = Self.makeEmptyMenu()
        menu.items = [
            statusMenuItem,
            toggleMenuItem,
            .separator(),
            proxyMenuItem,
            .separator(),
            openItem,
            gatewayUtilityItem,
            activityMonitorItem,
            .separator(),
            quitItem,
        ]
        return menu
    }

    private static func makeEmptyMenu() -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false
        return menu
    }

    // MARK: - State

    private func observeState() {
        withObservationTracking {
            updateState()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.observeState() }
        }
    }

    private func updateState() {
        let tunnel = container.tunnel
        let status = tunnel.rawStatus

        statusItem?.button?.image = NSImage(named: status == .connected ? "anywhere.fill" : "anywhere")

        statusMenuItem.title = activator.statusText(for: tunnel.status)
        statusMenuItem.image = status.menuIndicatorImage

        toggleMenuItem.title = switch status {
        case .connected, .connecting, .reasserting: String(localized: "Disconnect")
        case .disconnecting: String(localized: "Disconnecting")
        case .disconnected, .invalid: String(localized: "Connect")
        @unknown default: String(localized: "Connect")
        }
        toggleMenuItem.isEnabled = tunnel.isManagerReady
            && container.configurationStore.hasConfigurations
            && !status.isTransitioning
    }

    // MARK: - Proxies

    private func observeProxies() {
        withObservationTracking {
            updateProxies()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.observeProxies() }
        }
        updateLatencies()
    }

    private func updateProxies() {
        let configurations = container.configurationStore.configurations
        let chains = container.chainStore.chains
        let serverGroups = container.groupStore.groups(of: .servers)
        let chainGroups = container.groupStore.groups(of: .chains)

        proxyMenuItem.title = container.selection.selectedConfiguration?.name ?? String(localized: "No Proxy Selected")
        guard let menu = proxyMenuItem.submenu else { return }
        menu.removeAllItems()
        latencyMenuItems = []

        guard !configurations.isEmpty || !chains.isEmpty else {
            let emptyItem = NSMenuItem(title: String(localized: "No Proxies"), action: nil, keyEquivalent: "")
            emptyItem.isEnabled = false
            menu.addItem(emptyItem)
            return
        }

        let testItem = NSMenuItem(title: String(localized: "Test Latency"), action: #selector(testLatencies), keyEquivalent: "")
        testItem.target = self
        testItem.view = MenuRowView(title: testItem.title, dismissesMenu: false)
        menu.addItem(testItem)
        menu.addItem(.separator())

        let groupedConfigurationIds = Set(serverGroups.flatMap(\.memberIds))
        let standaloneConfigurations = configurations.filter {
            $0.subscriptionId == nil && !groupedConfigurationIds.contains($0.id)
        }
        let configurationSubmenus = serverGroups.map { group in
            submenuItem(group.name, items: group.memberIds.compactMap { id in
                configurations.first { $0.id == id }.map(configurationItem)
            })
        } + container.subscriptionStore.subscriptions.map { subscription in
            submenuItem(
                subscription.name,
                items: container.configurationStore.configurations(for: subscription).map(configurationItem)
            )
        }

        standaloneConfigurations.map(configurationItem).forEach(menu.addItem)
        if !standaloneConfigurations.isEmpty && !configurationSubmenus.isEmpty {
            menu.addItem(.separator())
        }
        configurationSubmenus.forEach(menu.addItem)

        guard !chains.isEmpty else { return }
        if !standaloneConfigurations.isEmpty || !configurationSubmenus.isEmpty {
            menu.addItem(.separator())
        }
        menu.addItem(.sectionHeader(title: String(localized: "Chains")))

        let groupedChainIds = Set(chainGroups.flatMap(\.memberIds))
        for chain in chains where !groupedChainIds.contains(chain.id) {
            menu.addItem(chainItem(chain))
        }
        for group in chainGroups {
            menu.addItem(submenuItem(group.name, items: group.memberIds.compactMap { id in
                chains.first { $0.id == id }.map(chainItem)
            }))
        }
    }

    private func configurationItem(_ configuration: ProxyConfiguration) -> NSMenuItem {
        let selection = container.selection
        let item = NSMenuItem(title: configuration.name, action: #selector(selectConfiguration), keyEquivalent: "")
        item.target = self
        item.representedObject = configuration
        item.state = selection.selectedChainId == nil && selection.selectedConfiguration?.id == configuration.id ? .on : .off
        item.view = MenuRowView(title: configuration.name)
        latencyMenuItems.append(item)
        return item
    }

    private func chainItem(_ chain: ProxyChain) -> NSMenuItem {
        let item = NSMenuItem(title: chain.name, action: #selector(selectChain), keyEquivalent: "")
        item.target = self
        item.representedObject = chain
        item.state = container.selection.selectedChainId == chain.id ? .on : .off
        item.isEnabled = chain.resolveComposite(from: container.configurationStore.configurations) != nil
        item.view = MenuRowView(title: chain.name)
        latencyMenuItems.append(item)
        return item
    }

    private func submenuItem(_ title: String, items: [NSMenuItem]) -> NSMenuItem {
        let submenu = Self.makeEmptyMenu()
        submenu.items = items
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.submenu = submenu
        return item
    }

    // MARK: - Latency

    private func observeLatencies() {
        withObservationTracking {
            updateLatencies()
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in self?.observeLatencies() }
        }
    }

    private func updateLatencies() {
        let latency = container.latency
        for item in latencyMenuItems {
            let result: LatencyResult? = switch item.representedObject {
            case let configuration as ProxyConfiguration: latency.latencyResults[configuration.id]
            case let chain as ProxyChain: latency.chainLatencyResults[chain.id]
            default: nil
            }
            (item.view as? MenuRowView)?.accessory = switch result {
            case .testing: .progress
            case .success(let milliseconds): .badge(Formatting.formatMilliseconds(milliseconds), NSColor(LatencyLabel.color(milliseconds)))
            case .failed: .badge(String(localized: "timeout"), .systemGray)
            case .insecure: .badge(String(localized: "insecure"), .systemGray)
            case nil: .none
            }
        }
    }

    // MARK: - Actions

    @objc private func toggleConnection() {
        container.tunnel.startError = nil
        operations.tunnel.toggle()
    }

    @objc private func selectConfiguration(_ sender: NSMenuItem) {
        guard sender.state == .off, let configuration = sender.representedObject as? ProxyConfiguration else { return }
        operations.selection.select(configuration)
    }

    @objc private func selectChain(_ sender: NSMenuItem) {
        guard sender.state == .off, let chain = sender.representedObject as? ProxyChain else { return }
        operations.selection.selectChain(chain, configurations: container.configurationStore.configurations)
    }

    @objc private func testLatencies() {
        operations.latency.testAll(container.configurationStore.configurations)
        operations.latency.testChains(container.chainStore.chains)
    }

    @objc private func openMainWindow() {
        EnvironmentValues().openWindow(id: "main")
        NSApplication.shared.activate()
    }

    @objc private func openActivityMonitor() {
        EnvironmentValues().openWindow(id: ActivityMonitorView.windowID)
        NSApplication.shared.activate()
    }

    @objc private func openGatewayUtility() {
        EnvironmentValues().openWindow(id: GatewayUtilityView.windowID)
        NSApplication.shared.activate()
    }
}
