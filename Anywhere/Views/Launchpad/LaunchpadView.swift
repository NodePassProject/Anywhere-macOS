//
//  LaunchpadView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import SwiftUI
import AppKit
import NetworkExtension
import AnywhereCore
import AnywhereData

struct LaunchpadView: View {
    @Environment(TunnelController.self) private var tunnelController
    @Environment(SystemExtensionActivator.self) private var activator
    @Environment(\.openWindow) private var openWindow

    @State private var connectionEffectsEnabled = false
    @State private var presentedNotice: ActivationNotice?

    var body: some View {
        MainControlView(
            connectionEffectsEnabled: connectionEffectsEnabled,
            notice: notice
        ) {
            presentedNotice = notice
        }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.default, value: activator.state)
            .alert(
                presentedNotice.map { Text($0.title) } ?? Text(verbatim: ""),
                isPresented: Binding(
                    get: { presentedNotice != nil },
                    set: { if !$0 { presentedNotice = nil } }
                ),
                presenting: presentedNotice
            ) { notice in
                if notice.opensSystemSettings {
                    Button("Cancel", role: .cancel) {}
                    Button("Open System Settings") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.LoginItems-Settings.extension") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .keyboardShortcut(.defaultAction)
                } else {
                    Button("Done") {}
                }
            } message: { notice in
                Text(notice.message)
            }
            .alert("VPN Error", isPresented: Binding(
                get: { tunnelController.startError != nil },
                set: { if !$0 { tunnelController.startError = nil } }
            )) {
                Button("OK") { tunnelController.startError = nil }
            } message: {
                Text(tunnelController.startError ?? "")
            }
            .onChange(of: tunnelController.isManagerReady, initial: true) { _, ready in
                guard ready, !connectionEffectsEnabled else { return }
                Task { @MainActor in connectionEffectsEnabled = true }
            }
    }

    private var notice: ActivationNotice? {
        switch activator.state {
        case .needsUserApproval:
            ActivationNotice(
                title: "Approval Required",
                message: "Allow the Anywhere network extension in System Settings › General › Login Items & Extensions, then connect again.",
                isCritical: false,
                opensSystemSettings: true
            )
        case .willCompleteAfterReboot:
            ActivationNotice(
                title: "Restart Required",
                message: "Restart your Mac to finish installing the network extension.",
                isCritical: false,
                opensSystemSettings: false
            )
        case .failed(let reason):
            ActivationNotice(
                title: "Activation Failed",
                message: "The network extension could not be activated.\n\n\(reason)",
                isCritical: true,
                opensSystemSettings: false
            )
        case .idle, .requesting, .activated:
            nil
        }
    }
}

struct ActivationNotice {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let isCritical: Bool
    let opensSystemSettings: Bool
}
