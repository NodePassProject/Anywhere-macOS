//
//  EnergyView.swift
//  Anywhere
//
//  Created by NodePassProject on 12/3/26.
//

import SwiftUI
import ServiceManagement
import AnywhereCore
import AnywhereData

struct EnergyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations

    @State private var launchAtLogin = EnergyView.isLaunchAtLoginEnabled
    @State private var connectOnLaunch = LaunchConnector.isEnabled
    @State private var powerMode = AWCore.getPowerMode()
    @State private var launchAtLoginError: String?

    private static var isLaunchAtLoginEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    var body: some View {
        Form {
            Section {
                Toggle(isOn: $launchAtLogin) {
                    TextWithColorfulIcon(title: "Launch at Login", systemName: "lock.fill", foregroundStyle: .white, backgroundStyle: Color.black.gradient)
                }
                Toggle(isOn: $connectOnLaunch) {
                    TextWithColorfulIcon(title: "Connect on Launch", systemName: "power", foregroundStyle: .white, backgroundStyle: Color.green.gradient)
                }
            }
            Section("Power Mode") {
                PowerModePicker(selection: $powerMode)
                    .padding(.vertical, 4)
            }
        }
        .formStyle(.grouped)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    if save() {
                        dismiss()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .alert("Error", isPresented: Binding(
            get: { launchAtLoginError != nil },
            set: { if !$0 { launchAtLoginError = nil } }
        )) {
            Button("OK") { launchAtLoginError = nil }
        } message: {
            Text(launchAtLoginError ?? "")
        }
    }

    private func save() -> Bool {
        LaunchConnector.isEnabled = connectOnLaunch
        if powerMode != AWCore.getPowerMode() {
            AWCore.setPowerMode(powerMode)
            operations.tunnel.reconnect()
        }
        guard launchAtLogin != Self.isLaunchAtLoginEnabled else { return true }
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            launchAtLogin = Self.isLaunchAtLoginEnabled
            launchAtLoginError = error.localizedDescription
            return false
        }
    }
}
