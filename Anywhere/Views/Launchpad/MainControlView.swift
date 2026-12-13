//
//  MainControlView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import SwiftUI
import NetworkExtension
import AnywhereCore
import AnywhereData

struct MainControlView: View {
    @Environment(Operations.self) private var operations
    @Environment(TunnelController.self) private var tunnelController
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(SystemExtensionActivator.self) private var activator
    @Environment(ConnectionStats.self) private var connectionStats
    @Environment(LicenseController.self) private var license

    let connectionEffectsEnabled: Bool
    let notice: ActivationNotice?
    let showNoticeDetails: () -> Void

    @State private var showingAddSheet = false

    private var isLoading: Bool { !configurationStore.isLoaded }

    private var isConnected: Bool {
        tunnelController.rawStatus == .connected
    }

    private var isTransitioning: Bool { tunnelController.rawStatus.isTransitioning }

    private var isPowerButtonDisabled: Bool {
        if configurationStore.hasConfigurations {
            if !isTransitioning {
                if tunnelController.isManagerReady {
                    return false
                }
            }
        }
        return true
    }

    var body: some View {
        MainControlLayout(idealSpacingRatio: 0.12, maxSpacing: 100, minSpacing: 20) {
            VStack(spacing: 20) {
                PowerButton(
                    isConnected: isConnected,
                    isDisabled: isPowerButtonDisabled,
                    animatesChanges: connectionEffectsEnabled
                ) {
                    guard !isLoading else { return }
                    if configurationStore.hasConfigurations {
                        if !isConnected, !license.isActivated {
                            license.present()
                            return
                        }
                        tunnelController.startError = nil
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                            operations.tunnel.toggle()
                        }
                    } else {
                        showingAddSheet = true
                    }
                }

                StatusLine(
                    text: activator.statusText(for: tunnelController.status),
                    isTransitioning: isTransitioning,
                    notice: notice,
                    showDetails: showNoticeDetails
                )
            }

            ConfigurationCapsule(showingAddSheet: $showingAddSheet)
                .frame(maxWidth: 420)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 24)
        .overlay(alignment: .top) {
            ZStack {
                if let proxyMode = connectionStats.proxyMode {
                    ProxyModeIndicator(proxyMode: proxyMode)
                        .transition(.scale(scale: 0.8).combined(with: .opacity))
                }
            }
            .padding(.top, 12)
            .frame(maxHeight: .infinity, alignment: .top)
            .ignoresSafeArea(edges: .top)
            .animation(connectionEffectsEnabled ? Animation.snappy : nil, value: connectionStats.proxyMode)
        }
        .animation(connectionEffectsEnabled ? Animation.bouncy : nil, value: isConnected)
        .sheet(isPresented: $showingAddSheet) {
            ImportProxyView()
                .environment(operations)
        }
    }
}

// MARK: - Layout

private struct MainControlLayout: Layout {
    let idealSpacingRatio: CGFloat
    let maxSpacing: CGFloat
    let minSpacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard let sizes = measure(subviews, width: proposal.width) else { return .zero }
        let idealSize = CGSize(
            width: max(sizes.group.width, sizes.capsule.width),
            height: sizes.group.height + maxSpacing + sizes.capsule.height
        )
        return proposal.replacingUnspecifiedDimensions(by: idealSize)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard let sizes = measure(subviews, width: bounds.width) else { return }
        let group = sizes.group, capsule = sizes.capsule

        let room = bounds.height - group.height - capsule.height
        let idealSpacing = min(max(bounds.height * idealSpacingRatio, minSpacing), maxSpacing)
        let spacing = max(min(idealSpacing, room), minSpacing)
        let contentHeight = group.height + spacing + capsule.height
        let centeredTop = bounds.midY - contentHeight / 2
        let top = max(bounds.minY, min(centeredTop, bounds.maxY - contentHeight))

        subviews[0].place(at: CGPoint(x: bounds.midX, y: top), anchor: .top, proposal: ProposedViewSize(group))
        subviews[1].place(at: CGPoint(x: bounds.midX, y: top + group.height + spacing), anchor: .top, proposal: ProposedViewSize(capsule))
    }

    private func measure(_ subviews: Subviews, width: CGFloat?) -> (group: CGSize, capsule: CGSize)? {
        guard subviews.count == 2 else { return nil }
        let proposal = ProposedViewSize(width: width, height: nil)
        return (subviews[0].sizeThatFits(proposal), subviews[1].sizeThatFits(proposal))
    }
}

// MARK: - Proxy Mode Indicator

private struct ProxyModeIndicator: View {
    let proxyMode: ProxyMode

    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: proxyMode.symbol)
                .font(.callout.weight(.bold))
                .foregroundStyle(.tint)
                .contentTransition(.symbolEffect(.replace))
            Text(proxyMode.title)
                .font(.body.weight(.semibold))
                .lineLimit(1)
                .contentTransition(.interpolate)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
        .glassEffect(glass, in: .capsule)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Mode")
        .accessibilityValue(proxyMode.title)
    }

    private var glass: Glass {
        if #available(macOS 27.0, *) {
            .regular
        } else {
            .clear
        }
    }
}

// MARK: - Power Button

private struct PowerButton: View {
    private static let circleDiameter: CGFloat = 140

    let isConnected: Bool
    let isDisabled: Bool
    let animatesChanges: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(.clear)
                    .frame(width: Self.circleDiameter, height: Self.circleDiameter)
                    .glassEffect(isConnected ? glass.tint(.white).interactive() : glass.interactive(), in: .circle)
                Image(systemName: "power")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 40)
                    .foregroundStyle(isConnected ? Color.accentColor : Color.primary)
            }
            .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(isDisabled)
        .help(isConnected ? "Disconnect" : "Connect")
        .animation(animatesChanges ? Animation.easeInOut(duration: 0.6) : nil, value: isConnected)
    }

    private var glass: Glass {
        if #available(macOS 27.0, *) {
            .regular
        } else {
            .clear
        }
    }
}

// MARK: - Status Line

private struct StatusLine: View {
    let text: String
    let isTransitioning: Bool
    let notice: ActivationNotice?
    let showDetails: () -> Void

    var body: some View {
        if let notice {
            Button(action: showDetails) {
                HStack(spacing: 6) {
                    Image(systemName: notice.isCritical ? "xmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(notice.isCritical ? .red : .orange)
                    Text(notice.title)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.tertiary)
                }
                .font(.headline)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Details")
        } else {
            HStack {
                if isTransitioning {
                    ProgressView()
                        .controlSize(.mini)
                }
                Text(text)
                    .font(.headline)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Configuration Capsule

private struct ConfigurationCapsule: View {
    @Environment(ProxySelection.self) private var selection
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(\.openWindow) private var openWindow

    @Binding var showingAddSheet: Bool

    var body: some View {
        if let configuration = selection.selectedConfiguration {
            selectedCapsule(configuration)
        } else if configurationStore.isLoaded {
            emptyCapsule
        } else {
            loadingCapsule
        }
    }

    private func selectedCapsule(_ configuration: ProxyConfiguration) -> some View {
        Button {
            openWindow(id: ProxiesView.windowID)
        } label: {
            ProminentGlassCapsule {
                HStack {
                    HStack {
                        Image("anywhere.fill")
                            .font(.body.weight(.medium))
                        Text(configuration.name)
                            .font(.body.weight(.medium))
                            .lineLimit(1)
                    }
                    Spacer()
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.primary.opacity(0.7))
                }
            }
        }
        .buttonStyle(.plain)
        .help("Select Proxy")
    }

    private var emptyCapsule: some View {
        Button {
            showingAddSheet = true
        } label: {
            ProminentGlassCapsule {
                HStack(spacing: 12) {
                    Image(systemName: "plus.circle.fill")
                        .font(.title2)
                        .foregroundStyle(.tint)
                    Text("Add a Configuration")
                        .font(.body.weight(.medium))
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
            }
        }
        .buttonStyle(.plain)
    }

    private var loadingCapsule: some View {
        ProminentGlassCapsule {
            HStack(spacing: 12) {
                ProgressView()
                    .controlSize(.small)
                Text("Loading…")
                    .font(.body.weight(.medium))
                    .foregroundStyle(.secondary)
                Spacer()
            }
        }
    }
}

private struct ProminentGlassCapsule<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        content
            .padding(16)
            .contentShape(Capsule())
            .glassEffect(glass.interactive(), in: .capsule)
    }

    private var glass: Glass {
        if #available(macOS 27.0, *) {
            .regular
        } else {
            .clear
        }
    }
}
