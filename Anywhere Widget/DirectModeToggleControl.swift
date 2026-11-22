//
//  DirectModeToggleControl.swift
//  Anywhere
//
//  Created by NodePassProject on 11/21/26.
//

import AppIntents
import SwiftUI
import WidgetKit
import AnywhereCore

struct DirectModeToggleControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: ControlCenterBridge.Kind.directModeToggle,
            provider: DirectModeProvider()
        ) { isDirect in
            ControlWidgetToggle(
                "Mode",
                isOn: isDirect,
                action: SwitchDirectModeIntent()
            ) { isDirect in
                Label(
                    isDirect ? "Direct Mode" : "Routed Mode",
                    systemImage: (isDirect ? ProxyMode.direct : .routed).symbol
                )
            }
        }
        .displayName("Direct Mode")
        .description("Switches between Routed Mode and Direct Mode.")
    }
}

struct DirectModeProvider: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        AWCore.getProxyMode() == .direct
    }
}

struct SwitchDirectModeIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Switch Mode"
    static let isDiscoverable = false

    @Parameter(title: "Direct Mode")
    var value: Bool

    func perform() async throws -> some IntentResult {
        AWCore.setProxyMode(value ? .direct : .routed)
        ControlCenter.shared.reloadControls(ofKind: ControlCenterBridge.Kind.globalModeToggle)
        ControlCenterBridge.send(.applyTunnelSettings)
        if ControlCenterBridge.publishedVPNState {
            AppLauncher.launchIfNeeded()
        }
        return .result()
    }
}
