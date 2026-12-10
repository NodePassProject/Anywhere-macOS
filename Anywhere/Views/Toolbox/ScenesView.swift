//
//  ScenesView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private struct SSIDProxyModeDraft: Identifiable, Equatable {
    let id = UUID()
    var ssid: String
    var proxyMode: ProxyMode
}

struct ScenesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WiFiNetworkMonitor.self) private var wifiNetworkMonitor

    @State private var proxyModeDraft = AWCore.getProxyMode()
    @State private var ssidDrafts: [SSIDProxyModeDraft] = []
    @State private var gatewayDetectionEnabled = false

    var body: some View {
        Form {
            Section {
                Picker(selection: $proxyModeDraft) {
                    ForEach(ProxyMode.allCases, id: \.self) { mode in
                        Label(mode.title, systemImage: mode.symbol).tag(mode)
                    }
                } label: {
                    TextWithColorfulIcon(title: "Mode", systemName: "gearshape.2.fill", foregroundStyle: .white, backgroundStyle: Color.purple.gradient)
                }
            } footer: {
                if let summary = proxyModeDraft.summary {
                    Text(summary)
                }
            }

            Section {
                DraftTable($ssidDrafts, value: \.ssid, prompt: "SSID", emptyText: "No SSIDs") {
                    SSIDProxyModeDraft(ssid: "", proxyMode: .direct)
                } accessory: { $draft in
                    Picker("Mode", selection: $draft.proxyMode) {
                        ForEach(ProxyMode.allCases, id: \.self) { mode in
                            Label(mode.title, systemImage: mode.symbol).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                }
            } header: {
                Text("Wi-Fi")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("The mode Anywhere switches to when connected to each SSID.")
                    if wifiNetworkMonitor.isAccessDenied {
                        Text("Anywhere cannot read the Wi-Fi name. Please allow Anywhere to access Location Services in System Settings.")
                            .foregroundStyle(.red)
                    }
                }
            }

            Section {
                Toggle("Anywhere Gateway Detection", isOn: $gatewayDetectionEnabled)
            } header: {
                Text("Gateway")
            } footer: {
                Text("Switches to \(ProxyMode.strictDirect.title) when this device is connected to Anywhere Gateway.")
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
                    save()
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .onAppear {
            loadInitial()
            wifiNetworkMonitor.requestAccess()
        }
    }

    private func loadInitial() {
        ssidDrafts = AWCore.getSSIDProxyModes().map { SSIDProxyModeDraft(ssid: $0.ssid, proxyMode: $0.proxyMode) }
        gatewayDetectionEnabled = AWCore.getGatewayDetectionEnabled()
    }

    private func save() {
        var seen = Set<String>()
        let ssidProxyModes = ssidDrafts.compactMap { draft -> SSIDProxyMode? in
            let trimmed = draft.ssid.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { return nil }
            return SSIDProxyMode(ssid: trimmed, proxyMode: draft.proxyMode)
        }
        var changed = false
        if proxyModeDraft != AWCore.getProxyMode() {
            AWCore.setProxyMode(proxyModeDraft)
            changed = true
        }
        if ssidProxyModes != AWCore.getSSIDProxyModes() {
            AWCore.setSSIDProxyModes(ssidProxyModes)
            changed = true
        }
        if gatewayDetectionEnabled != AWCore.getGatewayDetectionEnabled() {
            AWCore.setGatewayDetectionEnabled(gatewayDetectionEnabled)
            changed = true
        }
        if changed {
            AWNotificationCenter.post(.tunnelSettings)
        }
    }
}
