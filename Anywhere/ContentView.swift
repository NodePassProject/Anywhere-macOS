//
//  ContentView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct ContentView: View {
    @Environment(DeepLinkManager.self) private var deepLinkManager
    @Environment(LicenseController.self) private var license

    @State private var showingOnboarding = !AWCore.getOnboardingCompleted()
    @State private var deepLinkSheet: DeepLinkSheet?
    @State private var selectedPage = UserDefaults.standard.string(forKey: "initialPage").flatMap(Page.init(rawValue:)) ?? .launchpad

    var body: some View {
        @Bindable var license = license

        ZStack {
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .id(selectedPage)
                .transition(.blurFade)
        }
        .animation(.smooth(duration: 0.3), value: selectedPage)
        .overlay(alignment: .leading) {
            FloatingPageSwitcher(selection: $selectedPage)
        }
        .background {
            ThemeBackground()
                .ignoresSafeArea()
        }
        .toolbarBackgroundVisibility(.hidden, for: .windowToolbar)
        .frame(minWidth: 720, minHeight: 480)
        .sheet(isPresented: $showingOnboarding) {
            OnboardingView()
        }
        .sheet(item: $deepLinkSheet) { sheet in
            switch sheet {
            case .proxy(let link):
                ImportProxyView(link: link)
            case .ruleSet(let link):
                ImportRuleSetView(link: link)
            case .module(let link):
                ImportModuleView(link: link)
            }
        }
        .sheet(item: $license.prompt) { prompt in
            LicenseView(suggestedKey: prompt.key)
        }
        .onOpenURL { url in
            guard !showingOnboarding else { return }
            deepLinkManager.handle(url: url)
        }
        .onChange(of: deepLinkManager.url, initial: true) { _, link in
            guard let link else { return }
            deepLinkManager.url = nil
            deepLinkSheet = .proxy(link)
        }
        .onChange(of: deepLinkManager.ruleSetLink, initial: true) { _, link in
            guard let link else { return }
            deepLinkManager.ruleSetLink = nil
            deepLinkSheet = .ruleSet(link)
        }
        .onChange(of: deepLinkManager.moduleLink, initial: true) { _, link in
            guard let link else { return }
            deepLinkManager.moduleLink = nil
            deepLinkSheet = .module(link)
        }
        .onChange(of: deepLinkManager.licenseKey, initial: true) { _, key in
            guard let key else { return }
            deepLinkManager.licenseKey = nil
            license.present(key: key)
        }
    }

    @ViewBuilder
    private var page: some View {
        switch selectedPage {
        case .launchpad:
            LaunchpadView()
        case .dashboard:
            DashboardView()
        case .toolbox:
            ToolboxView()
        }
    }
}

private enum DeepLinkSheet: Identifiable {
    case proxy(String)
    case ruleSet(URL)
    case module(URL)

    var id: String {
        switch self {
        case .proxy(let link): "proxy:\(link)"
        case .ruleSet(let link): "ruleSet:\(link.absoluteString)"
        case .module(let link): "module:\(link.absoluteString)"
        }
    }
}
