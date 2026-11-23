//
//  AnywhereApp.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import SwiftUI
import AppIntents
import AnywhereCore
import AnywhereData

@main
struct AnywhereApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    @State private var settings: AppSettings
    @State private var deepLinkManager = DeepLinkManager()
    @State private var mitmCertificateController: MITMCertificateController
    @State private var systemExtensionActivator: SystemExtensionActivator
    @State private var container: AppContainer
    @State private var operations: Operations
    @State private var publisher: AWCorePublisher
    @State private var controlCenterService: ControlCenterService
    @State private var wifiNetworkMonitor: WiFiNetworkMonitor
    @State private var softwareUpdater: SoftwareUpdater
    @State private var menuBarController: MenuBarController

    init() {
        var environment = AWCore.Environment.appGroup
        environment.changes = .inProcess
        environment.certificateStorage = KeychainCertificateStorage()
        AWCore.bootstrap(environment)

        let provider = SystemExtensionTunnelProvider()
        let container = AppContainer(tunnelProvider: provider)
        let wifiNetworkMonitor = WiFiNetworkMonitor()
        let publisher = AWCorePublisher(tunnel: container.tunnel, wifi: wifiNetworkMonitor)
        container.start()
        let operations = Operations(container: container)
        let settings = AppSettings()

        AppDependencyManager.shared.add(dependency: container)
        AppDependencyManager.shared.add(dependency: operations)
        AppDependencyManager.shared.add(dependency: settings)

        Task {
            await CloudSync.shared.start { keys in
                await operations.reload(keys)
            } onFetchCompleted: {
                await operations.cloudFetchDidComplete()
            }
        }

        _settings = State(initialValue: settings)
        _mitmCertificateController = State(initialValue: MITMCertificateController())
        _systemExtensionActivator = State(initialValue: provider.systemExtensionActivator)
        _container = State(initialValue: container)
        _operations = State(initialValue: operations)
        _publisher = State(initialValue: publisher)
        _controlCenterService = State(initialValue: ControlCenterService(container: container, operations: operations))
        _wifiNetworkMonitor = State(initialValue: wifiNetworkMonitor)
        _softwareUpdater = State(initialValue: SoftwareUpdater())
        _menuBarController = State(initialValue: MenuBarController(
            container: container,
            operations: operations,
            activator: provider.systemExtensionActivator
        ))
    }

    var body: some Scene {
        Window("Anywhere", id: "main") {
            ContentView()
                .modifier(AppShortcutParametersSync())
                .modifier(appEnvironment)
        }
        .windowStyle(.hiddenTitleBar)
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(Self.defaultWindowSize)
        .handlesExternalEvents(matching: ["*"])
        .commands {
            CommandGroup(after: .appInfo) {
                Button("Check for Updates…") {
                    softwareUpdater.checkForUpdates()
                }
                .disabled(!softwareUpdater.canCheckForUpdates)
            }
        }

        Window("Proxies", id: ProxiesView.windowID) {
            ProxiesView()
                .modifier(appEnvironment)
        }
        .defaultSize(width: 860, height: 560)
        .handlesExternalEvents(matching: [])

        Window("Activity Monitor", id: ActivityMonitorView.windowID) {
            ActivityMonitorView()
                .modifier(appEnvironment)
        }
        .defaultSize(Self.defaultWindowSize)
        .handlesExternalEvents(matching: [])

        Window("Gateway Utility", id: GatewayUtilityView.windowID) {
            GatewayUtilityView()
                .modifier(appEnvironment)
        }
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(width: 840, height: 580)
        .handlesExternalEvents(matching: [])
    }

    private static let defaultWindowSize = CGSize(width: 960, height: 600)

    private var appEnvironment: AppEnvironmentModifier {
        AppEnvironmentModifier(
            settings: settings,
            deepLinkManager: deepLinkManager,
            mitmCertificateController: mitmCertificateController,
            activator: systemExtensionActivator,
            container: container,
            operations: operations,
            wifiNetworkMonitor: wifiNetworkMonitor,
            softwareUpdater: softwareUpdater
        )
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        AppIcon.current.apply()
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }
}

private struct AppEnvironmentModifier: ViewModifier {
    let settings: AppSettings
    let deepLinkManager: DeepLinkManager
    let mitmCertificateController: MITMCertificateController
    let activator: SystemExtensionActivator
    let container: AppContainer
    let operations: Operations
    let wifiNetworkMonitor: WiFiNetworkMonitor
    let softwareUpdater: SoftwareUpdater

    func body(content: Content) -> some View {
        content
            .environment(settings)
            .environment(softwareUpdater)
            .environment(deepLinkManager)
            .environment(mitmCertificateController)
            .environment(activator)
            .environment(wifiNetworkMonitor)
            .environment(operations)
            .environment(container.appState)
            .environment(container.tunnel)
            .environment(container.selection)
            .environment(container.latency)
            .environment(container.stats)
            .environment(container.configurationStore)
            .environment(container.chainStore)
            .environment(container.groupStore)
            .environment(container.subscriptionStore)
            .environment(container.routingRuleSetStore)
            .environment(container.mitmRuleSetStore)
            .environment(container.moduleStore)
            .environment(container.certificateStore)
    }
}
