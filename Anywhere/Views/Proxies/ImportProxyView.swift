//
//  ImportProxyView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import SwiftUI
import AppKit
import AnywhereCore
import AnywhereData

struct ImportProxyView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations
    @Environment(ConfigurationStore.self) private var configurationStore

    @State private var linkURL: String
    @State private var isLoading = false
    @State private var showingError = false
    @State private var errorMessage = ""
    @FocusState private var isLinkFocused: Bool

    init(link: String? = nil) {
        _linkURL = State(initialValue: link ?? "")
    }

    private var trimmedLink: String {
        linkURL.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Add Proxy")
                .font(.title2.weight(.semibold))
            Text("Supports proxy, subscription and Clash links")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField("Link", text: $linkURL)
                .textFieldStyle(.roundedBorder)
                .focused($isLinkFocused)
                .disabled(isLoading)
                .onSubmit { importFromString(linkURL) }
        }
        .padding(20)
        .frame(width: 440)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Continue") {
                    importFromString(linkURL)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(isLoading || trimmedLink.isEmpty)
            }
        }
        .alert("Import Failed", isPresented: $showingError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(errorMessage)
        }
        .onAppear {
            if linkURL.isEmpty {
                checkClipboard()
            }
            isLinkFocused = true
        }
    }

    private func checkClipboard() {
        guard let clip = NSPasteboard.general.string(forType: .string)?.trimmingCharacters(in: .whitespacesAndNewlines) else { return }
        if ProxyConfiguration.canParseURL(clip) || clip.hasPrefix("anywhere://add-proxy") || clip.hasPrefix("http://") || clip.hasPrefix("https://") {
            linkURL = clip
        }
    }

    private func importFromString(_ string: String) {
        var trimmedURL = string.trimmingCharacters(in: .whitespacesAndNewlines)

        if let embedded = DeepLinkManager.extractAddProxyLink(from: trimmedURL) {
            trimmedURL = embedded
        }

        if ProxyConfiguration.canParseURL(trimmedURL) {
            do {
                let configuration = try ProxyConfiguration.parse(url: trimmedURL)
                operations.configurations.add(configuration)
                operations.selection.selectIfNone(configuration)
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showingError = true
            }
        } else {
            fetchSubscription(url: trimmedURL)
        }
    }

    private func fetchSubscription(url: String) {
        isLoading = true
        Task {
            defer { isLoading = false }
            do {
                let result = try await SubscriptionFetcher.fetch(url: url)
                let subscription = Subscription(
                    name: result.name ?? URL(string: url)?.host ?? String(localized: "Subscription"),
                    url: url,
                    lastUpdate: Date(),
                    upload: result.upload,
                    download: result.download,
                    total: result.total,
                    expire: result.expire,
                    iconLight: result.iconLight,
                    iconDark: result.iconDark
                )
                operations.subscriptions.add(subscription, result: result)
                if let first = configurationStore.configurations(for: subscription).first {
                    operations.selection.selectIfNone(first)
                }
                dismiss()
            } catch {
                errorMessage = error.localizedDescription
                showingError = true
            }
        }
    }
}
