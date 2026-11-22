//
//  TrustedNetworkView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private struct TrustedSSIDDraft: Identifiable, Equatable {
    let id = UUID()
    var value: String
}

struct TrustedNetworkView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(WiFiNetworkMonitor.self) private var wifiNetworkMonitor

    @State private var proxyModeDraft = AWCore.getTrustedNetworkProxyMode()
    @State private var ssidDrafts: [TrustedSSIDDraft] = []

    var body: some View {
        Form {
            Section {
                Picker("Mode", selection: $proxyModeDraft) {
                    ForEach([ProxyMode.direct, ProxyMode.strictDirect], id: \.self) { mode in
                        Text(mode.title).tag(mode)
                    }
                }
            } footer: {
                Text("The mode Anywhere switches to on trusted networks.")
            }
            Section {
                DraftTable($ssidDrafts, value: \.value, prompt: "SSID", emptyText: "No trusted SSIDs") {
                    TrustedSSIDDraft(value: "")
                }
            } header: {
                Text("Trusted SSIDs")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("When connected to a trusted SSID, switch to the mode for trusted networks.")
                    if wifiNetworkMonitor.isAccessDenied {
                        Text("Anywhere cannot read the Wi-Fi name. Please allow Anywhere to access Location Services in System Settings.")
                            .foregroundStyle(.red)
                    }
                }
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
        ssidDrafts = AWCore.getTrustedSSIDs().map { TrustedSSIDDraft(value: $0) }
    }

    private func save() {
        var seen = Set<String>()
        let ssids = ssidDrafts.compactMap { draft -> String? in
            let trimmed = draft.value.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { return nil }
            return trimmed
        }
        var settingsChanged = false
        if proxyModeDraft != AWCore.getTrustedNetworkProxyMode() {
            AWCore.setTrustedNetworkProxyMode(proxyModeDraft)
            settingsChanged = true
        }
        if ssids != AWCore.getTrustedSSIDs() {
            AWCore.setTrustedSSIDs(ssids)
            settingsChanged = true
        }
        if settingsChanged {
            AWNotificationCenter.post(.tunnelSettings)
        }
    }
}
