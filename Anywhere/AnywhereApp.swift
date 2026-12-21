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

    @State private var container: AppContainer
    @State private var controlCenterService: ControlCenterService
    @State private var deepLinkManager = DeepLinkManager()
    @State private var licenseController: LicenseController
    @State private var menuBarController: MenuBarController
    @State private var mitmCertificateController: MITMCertificateController
    @State private var operations: Operations
    @State private var publisher: AWCorePublisher
    @State private var remoteControl: RemoteControlService
    @State private var settings: AppSettings
    @State private var shortcutCenter: GlobalShortcutCenter
    @State private var softwareUpdater: SoftwareUpdater
    @State private var systemExtensionActivator: SystemExtensionActivator
    @State private var wifiNetworkMonitor: WiFiNetworkMonitor

    init() {
        var environment = AWCore.Environment.appGroup
        environment.changes = .inProcess
        environment.certificateStorage = KeychainCertificateStorage()
        AWCore.bootstrap(environment)

        let licenseController = LicenseController()
        let provider = SystemExtensionTunnelProvider(license: licenseController)
        let container = AppContainer(tunnelProvider: provider)
        let wifiNetworkMonitor = WiFiNetworkMonitor()
        let publisher = AWCorePublisher(tunnel: container.tunnel, wifi: wifiNetworkMonitor)
        licenseController.onLeaseChange = { [publisher] token in
            publisher.publishLease(token)
        }
        container.start()
        let operations = Operations(container: container)
        let settings = AppSettings()
        let performer = ShortcutActionPerformer(container: container, operations: operations, settings: settings, license: licenseController)
        let shortcutCenter = GlobalShortcutCenter(performer: performer)
        LaunchConnector.start(container: container, operations: operations, license: licenseController)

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

        _container = State(initialValue: container)
        _controlCenterService = State(initialValue: ControlCenterService(container: container, operations: operations))
        _licenseController = State(initialValue: licenseController)
        _operations = State(initialValue: operations)
        _menuBarController = State(
            initialValue:
                MenuBarController(
                    container: container,
                    operations: operations,
                    settings: settings,
                    activator: provider.systemExtensionActivator,
                    performer: performer,
                    shortcutCenter: shortcutCenter
                )
        )
        _mitmCertificateController = State(initialValue: MITMCertificateController())
        _publisher = State(initialValue: publisher)
        _remoteControl = State(initialValue: RemoteControlService(container: container, operations: operations, settings: settings))
        _settings = State(initialValue: settings)
        _shortcutCenter = State(initialValue: shortcutCenter)
        _softwareUpdater = State(initialValue: SoftwareUpdater())
        _systemExtensionActivator = State(initialValue: provider.systemExtensionActivator)
        _wifiNetworkMonitor = State(initialValue: WiFiNetworkMonitor())
    }

    var body: some Scene {
        Window("Anywhere", id: "main") {
            ContentView()
                .modifier(AppShortcutParametersSync())
                .modifier(appEnvironment)
                .dynamicTypeSize(...DynamicTypeSize.large)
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
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .defaultSize(width: 860, height: 560)
        .handlesExternalEvents(matching: [])

        Window("Activity Monitor", id: ActivityMonitorView.windowID) {
            ActivityMonitorView()
                .modifier(appEnvironment)
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .defaultSize(Self.defaultWindowSize)
        .handlesExternalEvents(matching: [])

        Window("Gateway Utility", id: GatewayUtilityView.windowID) {
            GatewayUtilityView()
                .modifier(appEnvironment)
                .dynamicTypeSize(...DynamicTypeSize.large)
        }
        .windowBackgroundDragBehavior(.enabled)
        .defaultSize(width: 840, height: 580)
        .handlesExternalEvents(matching: [])
    }

    private static let defaultWindowSize = CGSize(width: 960, height: 600)

    private var appEnvironment: AppEnvironmentModifier {
        AppEnvironmentModifier(
            container: container,
            deepLinkManager: deepLinkManager,
            licenseController: licenseController,
            mitmCertificateController: mitmCertificateController,
            operations: operations,
            remoteControl: remoteControl,
            settings: settings,
            shortcutCenter: shortcutCenter,
            softwareUpdater: softwareUpdater,
            systemExtensionActivator: systemExtensionActivator,
            wifiNetworkMonitor: wifiNetworkMonitor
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
    let container: AppContainer
    let deepLinkManager: DeepLinkManager
    let licenseController: LicenseController
    let mitmCertificateController: MITMCertificateController
    let operations: Operations
    let remoteControl: RemoteControlService
    let settings: AppSettings
    let shortcutCenter: GlobalShortcutCenter
    let softwareUpdater: SoftwareUpdater
    let systemExtensionActivator: SystemExtensionActivator
    let wifiNetworkMonitor: WiFiNetworkMonitor

    func body(content: Content) -> some View {
        content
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
            .environment(deepLinkManager)
            .environment(licenseController)
            .environment(mitmCertificateController)
            .environment(operations)
            .environment(remoteControl)
            .environment(settings)
            .environment(shortcutCenter)
            .environment(softwareUpdater)
            .environment(systemExtensionActivator)
            .environment(wifiNetworkMonitor)
    }
}
