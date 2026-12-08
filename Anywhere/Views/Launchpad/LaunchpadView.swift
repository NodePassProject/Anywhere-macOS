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
            .overlay(alignment: .topLeading) {
                StatusCapsule(
                    text: activator.statusText(for: tunnelController.status),
                    indicatorColor: tunnelController.rawStatus.indicatorColor,
                    isTransitioning: tunnelController.rawStatus.isTransitioning,
                    notice: notice,
                    animatesChanges: connectionEffectsEnabled
                ) {
                    presentedNotice = notice
                }
                .padding(.leading, FloatingPageSwitcher.Metrics.edgeInset)
                .padding(.top, 8)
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

private struct StatusCapsule: View {
    let text: String
    let indicatorColor: Color
    let isTransitioning: Bool
    let notice: ActivationNotice?
    let animatesChanges: Bool
    let showDetails: () -> Void

    var body: some View {
        Group {
            if notice != nil {
                Button(action: showDetails) {
                    label
                }
                .buttonStyle(.plain)
                .glassEffect(glass.interactive(), in: .capsule)
                .help("Details")
            } else {
                label
                    .glassEffect(glass, in: .capsule)
            }
        }
        .animation(animatesChanges ? Animation.snappy : nil, value: text)
    }

    private var label: some View {
        HStack(spacing: 6) {
            if let notice {
                Image(systemName: notice.isCritical ? "xmark.circle.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(notice.isCritical ? .red : .orange)
                Text(notice.title)
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.tertiary)
            } else {
                Image(systemName: "circle.fill")
                    .font(.system(size: 6))
                    .foregroundStyle(indicatorColor)
                    .symbolEffect(.pulse, isActive: isTransitioning)
                Text(text)
                    .contentTransition(.interpolate)
            }
        }
        .font(.subheadline.weight(.semibold))
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .contentShape(Capsule())
    }

    private var glass: Glass {
        if #available(macOS 27.0, *) {
            .regular
        } else {
            .clear
        }
    }
}
