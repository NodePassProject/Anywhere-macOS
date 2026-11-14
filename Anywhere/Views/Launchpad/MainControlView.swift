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
    @Environment(SystemExtensionActivator.self) private var activator
    @Environment(ProxySelection.self) private var proxySelection
    @Environment(LatencyCenter.self) private var latencyCenter
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(GroupStore.self) private var groupStore
    @Environment(SubscriptionStore.self) private var subscriptionStore

    let connectionEffectsEnabled: Bool

    @State private var showingProxiesView = false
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
                    indicatorColor: tunnelController.rawStatus.indicatorColor,
                    isDisabled: isPowerButtonDisabled,
                    animatesChanges: connectionEffectsEnabled
                ) {
                    guard !isLoading else { return }
                    if configurationStore.hasConfigurations {
                        tunnelController.startError = nil
                        withAnimation(.spring(response: 0.5, dampingFraction: 0.7)) {
                            operations.tunnel.toggle()
                        }
                    } else {
                        showingAddSheet = true
                    }
                }

                let status = tunnelController.status
                HStack {
                    if status.isTransitioning {
                        ProgressView()
                            .controlSize(.mini)
                    }
                    Text(activator.statusText(for: status))
                        .font(.headline)
                        .foregroundStyle(.secondary)
                }
            }

            ConfigurationCapsule(
                isConnected: isConnected,
                showingProxiesPage: $showingProxiesView,
                showingAddSheet: $showingAddSheet
            )
            .frame(maxWidth: 420)
        }
        .padding(.horizontal, 32)
        .padding(.vertical, 24)
        .animation(connectionEffectsEnabled ? Animation.bouncy : nil, value: isConnected)
        .sheet(isPresented: $showingProxiesView) {
            ProxiesView()
                .environment(operations)
                .environment(tunnelController)
                .environment(proxySelection)
                .environment(latencyCenter)
                .environment(configurationStore)
                .environment(chainStore)
                .environment(groupStore)
                .environment(subscriptionStore)
        }
        .sheet(isPresented: $showingAddSheet) {
            ImportProxyView()
                .environment(operations)
                .environment(configurationStore)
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

// MARK: - Power Button

private struct PowerButton: View {
    private static let circleDiameter: CGFloat = 140

    let isConnected: Bool
    let indicatorColor: Color
    let isDisabled: Bool
    let animatesChanges: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            ZStack {
                Circle()
                    .fill(.clear)
                    .frame(width: Self.circleDiameter, height: Self.circleDiameter)
                    .glassEffect(glass, in: .circle)
                ZStack {
                    Image(systemName: "power")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 40)
                    Image(systemName: "circle.fill")
                        .resizable()
                        .scaledToFit()
                        .frame(height: 5)
                        .foregroundStyle(indicatorColor)
                        .offset(y: 45)
                }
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

// MARK: - Configuration Capsule

private struct ConfigurationCapsule: View {
    @Environment(ProxySelection.self) private var selection
    @Environment(ConfigurationStore.self) private var configurationStore

    let isConnected: Bool
    @Binding var showingProxiesPage: Bool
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
            showingProxiesPage = true
        } label: {
            ProminentCapsule {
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
            ProminentCapsule {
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
        ProminentCapsule {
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

private struct ProminentCapsule<Content: View>: View {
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
