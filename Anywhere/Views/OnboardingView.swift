//
//  OnboardingView.swift
//  Anywhere
//
//  Created by NodePassProject on 12/11/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct OnboardingView: View {
    private enum Page: Int, CaseIterable {
        case countryBypass
        case adBlock
        case powerMode
    }

    private static let rejectConfigurationId = "REJECT"
    private static let width: CGFloat = 520
    private static let height: CGFloat = 360
    private static let symbolHeight: CGFloat = 56

    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations
    @Environment(RoutingRuleSetStore.self) private var routingRuleSetStore

    @State private var bypassCountryCode = AWCore.getBypassCountryCode()
    @State private var currentPage = Page.countryBypass
    @State private var adBlockEnabled = false
    @State private var powerMode = AWCore.getPowerMode()

    var body: some View {
        ZStack {
            switch currentPage {
            case .countryBypass: countryBypassPage
            case .adBlock: adBlockPage
            case .powerMode: powerModePage
            }
        }
        .animation(.default, value: currentPage)
        .frame(width: Self.width, height: Self.height)
        .interactiveDismissDisabled()
        .toolbar {
            if let previousPage = Page(rawValue: currentPage.rawValue - 1) {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back") {
                        currentPage = previousPage
                    }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(currentPage == Page.allCases.last ? "Get Started" : "Next") {
                    if let nextPage = Page(rawValue: currentPage.rawValue + 1) {
                        currentPage = nextPage
                    } else {
                        finishOnboarding()
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .onAppear {
            if bypassCountryCode.isEmpty, let country = CountryBypassCatalog.shared.suggestedCountryCode() {
                bypassCountryCode = country
            }
            adBlockEnabled = isAdBlockAssigned
        }
    }

    // MARK: - Page Header

    private func pageHeader(symbol: String, title: LocalizedStringKey, description: LocalizedStringKey) -> some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 48))
                .foregroundStyle(Color.accentColor)
                .frame(height: Self.symbolHeight)

            VStack(spacing: 6) {
                Text(title)
                    .font(.title.bold())
                    .foregroundStyle(.primary)
                Text(description)
                    .font(.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.top, 20)
        .padding(.bottom, 14)
    }

    // MARK: - Page 1: Country Bypass

    private var countryBypassPage: some View {
        Form {
            Section {
                Picker("Country Bypass", selection: $bypassCountryCode) {
                    Text("Disable").tag("")
                    ForEach(CountryBypassCatalog.shared.supportedCountryCodes, id: \.self) { code in
                        Text(countryLabel(for: code)).tag(code)
                    }
                }
            } header: {
                pageHeader(
                    symbol: "globe.americas.fill",
                    title: "Country Bypass",
                    description: "Route traffic to your home country directly, bypassing the proxy for faster local access."
                )
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Page 2: AD Block

    private var adBlockPage: some View {
        Form {
            Section {
                Toggle("Block Advertisements", isOn: $adBlockEnabled)
            } header: {
                pageHeader(
                    symbol: "shield.checkered",
                    title: "Block Advertisements",
                    description: "Block ads and trackers at the network level for a cleaner browsing experience."
                )
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Page 3: Power Mode

    private var powerModePage: some View {
        Form {
            Section {
                PowerModePicker(selection: $powerMode)
                    .padding(.vertical, 4)
            } header: {
                pageHeader(
                    symbol: "bolt.fill",
                    title: "Power Mode",
                    description: "Choose between higher peak performance and better energy efficiency."
                )
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Actions

    private var isAdBlockAssigned: Bool {
        routingRuleSetStore.adBlockRuleSet?.assignedConfigurationId == Self.rejectConfigurationId
    }

    private func finishOnboarding() {
        if adBlockEnabled != isAdBlockAssigned, let adBlockRuleSet = routingRuleSetStore.adBlockRuleSet {
            operations.routingRuleSets.updateAssignment(adBlockRuleSet, configurationId: adBlockEnabled ? Self.rejectConfigurationId : nil)
        }

        operations.routingRuleSets.setBypassCountryCode(bypassCountryCode)

        if powerMode != AWCore.getPowerMode() {
            AWCore.setPowerMode(powerMode)
            operations.tunnel.reconnect()
        }

        AWCore.setOnboardingCompleted(true)

        dismiss()
    }

    // MARK: - Helpers

    private func flag(for countryCode: String) -> String {
        String(countryCode.unicodeScalars.compactMap {
            UnicodeScalar(127397 + $0.value)
        }.map(Character.init))
    }

    private func countryLabel(for code: String) -> String {
        let name = Locale.current.localizedString(forRegionCode: code) ?? code
        return "\(flag(for: code)) \(name)"
    }
}
