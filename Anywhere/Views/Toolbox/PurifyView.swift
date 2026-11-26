//
//  PurifyView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private struct PurifyDraft: Equatable {
    var blockUDP = AWCore.getBlockUDP()
    var quicPolicy = AWCore.getQUICPolicy()
    var blockWebRTC = AWCore.getBlockWebRTC()
    var preventDNSLeak = AWCore.getPreventDNSLeak()

    func store() {
        AWCore.setBlockUDP(blockUDP)
        AWCore.setQUICPolicy(quicPolicy)
        AWCore.setBlockWebRTC(blockWebRTC)
        AWCore.setPreventDNSLeak(preventDNSLeak)
    }
}

struct PurifyView: View {
    private static let rejectConfigurationId = "REJECT"

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(Operations.self) private var operations
    @Environment(RoutingRuleSetStore.self) private var routingRuleSetStore

    @State private var draft = PurifyDraft()
    @State private var adBlockEnabled = false

    var body: some View {
        Form {
            Section {
                Toggle("Block UDP", isOn: $draft.blockUDP)
            }
            Section {
                Picker("Block QUIC", selection: $draft.quicPolicy) {
                    ForEach(QUICPolicy.allCases, id: \.self) { policy in
                        Text(policy.title).tag(policy)
                    }
                }
                .disabled(draft.blockUDP)
            } footer: {
                Text("QUIC connections through proxies may cause instability and increased wait time.")
            }
            Section {
                Toggle("Block WebRTC", isOn: $draft.blockWebRTC)
                    .disabled(draft.blockUDP)
            } footer: {
                Text("Stop your device from being a CDN node without permission.")
            }
            Section {
                Toggle("Block Advertisements", isOn: $adBlockEnabled)
            }
            Section {
                let enforced = settings.proxyMode.enforcedPreventDNSLeak
                Toggle("Prevent DNS Leak", isOn: enforced.map { .constant($0) } ?? $draft.preventDNSLeak)
                    .disabled(enforced != nil)
            } footer: {
                Text("Provide extra DNS security.")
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
        .onAppear { loadInitial() }
    }

    private var isAdBlockAssigned: Bool {
        routingRuleSetStore.adBlockRuleSet?.assignedConfigurationId == Self.rejectConfigurationId
    }

    private func loadInitial() {
        adBlockEnabled = isAdBlockAssigned
    }

    private func save() {
        if draft != PurifyDraft() {
            draft.store()
            AWNotificationCenter.post(.tunnelSettings)
        }
        if adBlockEnabled != isAdBlockAssigned, let adBlockRuleSet = routingRuleSetStore.adBlockRuleSet {
            operations.routingRuleSets.updateAssignment(adBlockRuleSet, configurationId: adBlockEnabled ? Self.rejectConfigurationId : nil)
        }
    }
}
