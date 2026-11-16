//
//  DashboardView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/12/26.
//

import SwiftUI
import NetworkExtension
import AnywhereCore
import AnywhereData

struct DashboardView: View {
    @Environment(TunnelController.self) private var tunnelController
    @Environment(ConnectionStats.self) private var connectionStats

    private static let resetButtonDiameter: CGFloat = 44
    private static let resetButtonInset: CGFloat = 16

    @State private var viewportHeight: CGFloat = 0

    private var isConnected: Bool {
        tunnelController.rawStatus == .connected
    }

    private var maxGridWidth: CGFloat {
        StatCardSize.gridWidth(
            columns: ConnectionStatsView.maxColumnCount,
            unitLength: StatCardSize.maxUnitLength
        )
    }

    var body: some View {
        ZStack {
            if isConnected {
                ScrollView {
                    ConnectionStatsView()
                        .frame(maxWidth: maxGridWidth)
                        .padding(.vertical, 16)
                        .padding(.horizontal, FloatingPageSwitcher.Metrics.contentInset)
                        .frame(maxWidth: .infinity, minHeight: viewportHeight)
                }
                .scrollBounceBehavior(.basedOnSize, axes: .vertical)
                .scrollIndicators(.never)
                .transition(.blurFade)
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    viewportHeight = height
                }
            } else {
                ContentUnavailableView("Not Connected", systemImage: "power")
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if isConnected {
                resetButton
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(.smooth(duration: 0.3), value: isConnected)
    }

    private var resetButton: some View {
        Button {
            Task { await connectionStats.resetStats() }
        } label: {
            Image(systemName: "0.circle")
                .font(.system(size: 17, weight: .medium))
                .frame(width: Self.resetButtonDiameter, height: Self.resetButtonDiameter)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .circle)
        .help("Reset Stats")
        .accessibilityLabel("Reset Stats")
        .padding(Self.resetButtonInset)
    }
}
