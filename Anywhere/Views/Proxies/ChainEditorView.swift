//
//  ChainEditorView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct ChainEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(SubscriptionStore.self) private var subscriptionStore

    let chain: ProxyChain?
    let onSave: (ProxyChain) -> Void

    @State private var name = ""
    @State private var proxyIds: [UUID] = []
    @State private var selection: UUID?

    init(chain: ProxyChain? = nil, onSave: @escaping (ProxyChain) -> Void) {
        self.chain = chain
        self.onSave = onSave
    }

    private var proxies: [ProxyConfiguration] {
        proxyIds.compactMap { id in
            configurationStore.configurations.first { $0.id == id }
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && proxies.count >= 2
    }

    var body: some View {
        Form {
            Section {
                TextField(text: $name, prompt: Text("Name")) {
                    TextWithColorfulIcon(title: "Name", systemName: "tag.fill", foregroundStyle: .white, backgroundStyle: Color.gray.gradient)
                }
                .autocorrectionDisabled()
            }

            Section {
                proxyList
            } header: {
                Text("Proxies")
            } footer: {
                if proxies.count < 2 {
                    Text("Add at least 2 proxies to form a chain.")
                }
            }

            if proxies.count >= 2 {
                Section("Route Preview") {
                    routePreview
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 480)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Done") {
                    save()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!canSave)
            }
        }
        .onAppear { loadInitial() }
    }

    // MARK: - Proxies

    private var proxyList: some View {
        let proxies = proxies
        return ReorderableList(
            proxies,
            selection: $selection,
            bar: AddRemoveBar(
                isAddDisabled: !hasCandidates,
                isRemoveDisabled: selection == nil,
                remove: removeSelectedProxy
            ) {
                addMenu
            }
        ) { source, destination in
            proxyIds.move(fromOffsets: source, toOffset: destination)
        } row: { index, proxy in
            proxyRow(proxy, index: index, count: proxies.count)
        }
    }

    private func proxyRow(_ proxy: ProxyConfiguration, index: Int, count: Int) -> some View {
        HStack(spacing: 8) {
            Text(index + 1, format: .number)
                .font(.caption2.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(index == 0 ? Color.blue : index == count - 1 ? Color.green : Color.secondary, in: .circle)
            Text(proxy.name)
                .lineLimit(1)
            if !proxy.isDirect {
                Text(verbatim: "\(proxy.serverAddress):\(proxy.serverPort)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            Spacer()
            if index == 0 {
                Text("Entry")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else if index == count - 1 {
                Text("Exit")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - Add

    private var standaloneCandidates: [ProxyConfiguration] {
        let excluded = Set(proxyIds)
        return configurationStore.configurations.filter { $0.subscriptionId == nil && !excluded.contains($0.id) && !$0.isDirect }
    }

    private func candidates(for subscription: Subscription) -> [ProxyConfiguration] {
        let excluded = Set(proxyIds)
        return configurationStore.configurations(for: subscription).filter { !excluded.contains($0.id) && !$0.isDirect }
    }

    private var hasCandidates: Bool {
        let excluded = Set(proxyIds)
        return configurationStore.configurations.contains { !excluded.contains($0.id) && !$0.isDirect }
    }

    @ViewBuilder
    private var addMenu: some View {
        ForEach(standaloneCandidates) { proxy in
            Button(proxy.name) {
                proxyIds.append(proxy.id)
            }
        }
        Section {
            ForEach(subscriptionStore.subscriptions) { subscription in
                let candidates = candidates(for: subscription)
                if !candidates.isEmpty {
                    Menu(subscription.name) {
                        ForEach(candidates) { proxy in
                            Button(proxy.name) {
                                proxyIds.append(proxy.id)
                            }
                        }
                    }
                }
            }
        }
    }

    private func removeSelectedProxy() {
        guard let index = proxyIds.firstIndex(where: { $0 == selection }) else { return }
        proxyIds.remove(at: index)
        selection = proxyIds.indices.contains(index) ? proxyIds[index] : proxyIds.last
    }

    // MARK: - Route Preview

    private var routePreview: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                Text("You")
                    .foregroundStyle(.secondary)
                ForEach(proxies) { proxy in
                    Image(systemName: "arrow.right")
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                    Text(proxy.name)
                        .lineLimit(1)
                }
                Image(systemName: "arrow.right")
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                Text("Target")
                    .foregroundStyle(.secondary)
            }
            .font(.callout.weight(.medium))
        }
    }

    // MARK: - Chain

    private func loadInitial() {
        guard let chain else { return }
        name = chain.name
        let known = Set(configurationStore.configurations.map(\.id))
        proxyIds = chain.proxyIds.filter { known.contains($0) }
    }

    private func save() {
        var result = chain ?? ProxyChain(name: name)
        result.name = name.trimmingCharacters(in: .whitespaces)
        result.proxyIds = proxyIds
        onSave(result)
        dismiss()
    }
}
