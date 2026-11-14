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

    @State private var ssidDrafts: [TrustedSSIDDraft] = []

    var body: some View {
        Form {
            Section {
                DraftTable($ssidDrafts, value: \.value, prompt: "SSID", emptyText: "No trusted SSIDs") {
                    TrustedSSIDDraft(value: "")
                }
            } header: {
                Text("Trusted SSIDs")
            } footer: {
                VStack(alignment: .leading, spacing: 4) {
                    Text("When connected to a trusted SSID, enable Direct Mode.")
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
        guard ssids != AWCore.getTrustedSSIDs() else { return }
        AWCore.setTrustedSSIDs(ssids)
        AWNotificationCenter.post(.tunnelSettings)
    }
}
