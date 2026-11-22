//
//  GlobalModeToggleControl.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import AppIntents
import SwiftUI
import WidgetKit
import AnywhereCore

struct GlobalModeToggleControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: ControlCenterBridge.Kind.globalModeToggle,
            provider: GlobalModeProvider()
        ) { isGlobal in
            ControlWidgetToggle(
                "Mode",
                isOn: isGlobal,
                action: SwitchGlobalModeIntent()
            ) { isGlobal in
                Label(
                    isGlobal ? "Global Mode" : "Routed Mode",
                    systemImage: (isGlobal ? ProxyMode.global : .routed).symbol
                )
            }
        }
        .displayName("Global Mode")
        .description("Switches between Routed Mode and Global Mode.")
    }
}

struct GlobalModeProvider: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        AWCore.getProxyMode() == .global
    }
}

struct SwitchGlobalModeIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Switch Mode"
    static let isDiscoverable = false

    @Parameter(title: "Global Mode")
    var value: Bool

    func perform() async throws -> some IntentResult {
        AWCore.setProxyMode(value ? .global : .routed)
        ControlCenter.shared.reloadControls(ofKind: ControlCenterBridge.Kind.directModeToggle)
        ControlCenterBridge.send(.applyTunnelSettings)
        if ControlCenterBridge.publishedVPNState {
            AppLauncher.launchIfNeeded()
        }
        return .result()
    }
}
