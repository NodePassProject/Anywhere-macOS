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
        MainControlView(connectionEffectsEnabled: connectionEffectsEnabled)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .overlay(alignment: .bottom) {
                if let notice {
                    ActivationNoticeBanner(notice: notice) {
                        presentedNotice = notice
                    }
                    .padding([.horizontal, .bottom], 16)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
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

private struct ActivationNotice {
    let title: LocalizedStringResource
    let message: LocalizedStringResource
    let isCritical: Bool
    let opensSystemSettings: Bool
}

private struct ActivationNoticeBanner: View {
    let notice: ActivationNotice
    let showDetails: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Image(systemName: notice.isCritical ? "xmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(notice.isCritical ? .red : .orange)
                Text(notice.title)
                    .font(.callout.weight(.medium))
                    .lineLimit(1)
            }
            Button("Details", action: showDetails)
                .buttonStyle(.bordered)
                .buttonBorderShape(.capsule)
                .controlSize(.small)
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .glassEffect(.regular, in: .capsule)
    }
}
