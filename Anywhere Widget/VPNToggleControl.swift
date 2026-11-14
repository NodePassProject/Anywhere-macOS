//
//  VPNToggleControl.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import AppIntents
import SwiftUI
import WidgetKit
import AnywhereCore

struct VPNToggleControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(
            kind: ControlCenterBridge.Kind.vpnToggle,
            provider: VPNStatusProvider()
        ) { isOn in
            ControlWidgetToggle(
                "VPN",
                isOn: isOn,
                action: ToggleVPNIntent()
            ) { isOn in
                Label(
                    isOn ? "Connected" : "Disconnected",
                    image: "anywhere.fill"
                )
            }
        }
        .displayName("Toggle VPN")
        .description("Toggle VPN connection on or off.")
    }
}

struct VPNStatusProvider: ControlValueProvider {
    var previewValue: Bool { false }

    func currentValue() async throws -> Bool {
        ControlCenterBridge.isVPNOn
    }
}

struct ToggleVPNIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Toggle VPN"
    static let isDiscoverable = false

    @Parameter(title: "VPN Enabled")
    var value: Bool

    func perform() async throws -> some IntentResult {
        ControlCenterBridge.send(value ? .connect : .disconnect)
        AppLauncher.launchIfNeeded()
        return .result()
    }
}
