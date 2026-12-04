//
//  AboutView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private enum AboutPane: CaseIterable, Identifiable {
    case about
    case throughputTest
    case acknowledgements

    var id: Self { self }

    var title: String.LocalizationValue {
        switch self {
        case .about: "About"
        case .throughputTest: "Throughput Test"
        case .acknowledgements: "Acknowledgements"
        }
    }

    var symbol: String {
        switch self {
        case .about: "info.circle.fill"
        case .throughputTest: "speedometer"
        case .acknowledgements: "doc.text.fill"
        }
    }
    
    var tint: Color {
        switch self {
        case .about, .acknowledgements: .gray
        case .throughputTest: .blue
        }
    }
}

struct AboutView: View {
    private static let telegramGroupURL = URL(string: "https://t.me/anywhere_official_group")!

    @Environment(\.dismiss) private var dismiss
    @Environment(SoftwareUpdater.self) private var softwareUpdater

    @State private var selectedPane = AboutPane.about

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(AboutPane.allCases, selection: $selectedPane) { pane in
                TextWithColorfulIcon(title: pane.title, systemName: pane.symbol, foregroundStyle: .white, backgroundStyle: pane.tint.gradient)
            }
            .sheetSplitViewSidebarWidth()
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                switch selectedPane {
                case .about:
                    aboutSections
                case .throughputTest:
                    ThroughputTestView()
                case .acknowledgements:
                    AcknowledgementsView()
                }
            }
            .formStyle(.grouped)
            .sheetSplitViewDetailWidth()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .sheetSplitViewFrame()
    }

    @ViewBuilder
    private var aboutSections: some View {
        @Bindable var softwareUpdater = softwareUpdater

        Section {
            HStack(spacing: 14) {
                if let icon = AppIcon.current.image {
                    Image(nsImage: icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 64, height: 64)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(Self.name)
                        .font(.title2.weight(.semibold))
                    Text(Self.version)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                Spacer()
                Button("Check for Updates…") {
                    softwareUpdater.checkForUpdates()
                }
                .disabled(!softwareUpdater.canCheckForUpdates)
            }
            .padding(.vertical, 4)
        }
        Section {
            Toggle("Check for updates automatically", isOn: $softwareUpdater.automaticallyChecksForUpdates)
                .disabled(!softwareUpdater.isConfigured)
        }
        Section {
            Link(destination: Self.telegramGroupURL) {
                HStack {
                    TextWithColorfulIconAndCustomImage(title: "Join Telegram Group", imageName: "TelegramSymbol", foregroundStyle: .white, backgroundStyle: Color.blue.gradient)
                    Spacer()
                    Image(systemName: "arrow.up.right")
                        .font(.footnote.bold())
                        .foregroundStyle(.secondary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
        }
    }

    private static var name: String {
        let info = Bundle.main.infoDictionary
        return info?["CFBundleDisplayName"] as? String ?? info?["CFBundleName"] as? String ?? "Anywhere"
    }

    private static var version: String {
        let info = Bundle.main.infoDictionary
        let version = info?["CFBundleShortVersionString"] as? String ?? "—"
        let build = info?["CFBundleVersion"] as? String ?? "—"
        return "Version \(version) (\(build))"
    }
}
