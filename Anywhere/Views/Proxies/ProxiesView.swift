//
//  ProxiesView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import SwiftUI
import AppKit
import UniformTypeIdentifiers
import AnywhereCore
import AnywhereData

private enum ProxyType: String {
    case servers, chains
}

struct ProxiesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations
    @Environment(ProxySelection.self) private var proxySelection
    @Environment(LatencyCenter.self) private var latencyCenter
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(GroupStore.self) private var groupStore
    @Environment(SubscriptionStore.self) private var subscriptionStore

    @State private var proxyRowsBox = ViewScoped<ProxyRowCoordinator>()
    @State private var chainRowsBox = ViewScoped<ChainRowCoordinator>()
    private var coordinator: ProxyRowCoordinator {
        proxyRowsBox {
            ProxyRowCoordinator(configurationStore: configurationStore, selection: proxySelection, latency: latencyCenter)
        }
    }
    private var chainCoordinator: ChainRowCoordinator {
        chainRowsBox {
            ChainRowCoordinator(chainStore: chainStore, configurationStore: configurationStore, selection: proxySelection, latency: latencyCenter)
        }
    }

    @State private var proxyType: ProxyType = AWCore.getProxiesPageProxyType().flatMap(ProxyType.init(rawValue:)) ?? .servers
    @State private var expandedContainerIds: Set<UUID> = []

    @State private var showingImportSheet = false
    @State private var showingFileImporter = false
    @State private var showingManualAddSheet = false
    @State private var showingChainAddSheet = false
    @State private var showingNotEnoughProxiesAlert = false
    @State private var showingImportError = false
    @State private var importErrorMessage = ""

    @State private var configurationToEdit: ProxyConfiguration?
    @State private var chainToEdit: ProxyChain?

    @State private var showingGroupAddSheet = false
    @State private var showingReorderSheet = false
    @State private var groupToEdit: ProxyGroup?
    @State private var subscriptionToEdit: Subscription?

    @State private var updatingSubscriptionIds: Set<UUID> = []
    @State private var showingSubscriptionError = false
    @State private var subscriptionErrorMessage = ""

    private var serverGroups: [ProxyGroup] { groupStore.groups(of: .servers) }
    private var chainGroups: [ProxyGroup] { groupStore.groups(of: .chains) }

    private var standaloneItems: [ProxyListItem] {
        let grouped = Set(serverGroups.flatMap(\.memberIds))
        return coordinator.models.filter { $0.subscriptionId == nil && !grouped.contains($0.id) }
    }

    private var ungroupedChainItems: [ChainListItem] {
        let grouped = Set(chainGroups.flatMap(\.memberIds))
        return chainCoordinator.models.filter { !grouped.contains($0.id) }
    }

    private func items(for subscription: Subscription) -> [ProxyListItem] {
        coordinator.models.filter { $0.subscriptionId == subscription.id }
    }

    private func serverMembers(of group: ProxyGroup) -> [ProxyListItem] {
        group.memberIds.compactMap { coordinator.model(for: $0) }
    }

    private func chainMembers(of group: ProxyGroup) -> [ChainListItem] {
        group.memberIds.compactMap { chainCoordinator.model(for: $0) }
    }

    private var isEmpty: Bool {
        switch proxyType {
        case .servers: configurationStore.configurations.isEmpty && serverGroups.isEmpty
        case .chains: chainCoordinator.models.isEmpty && chainGroups.isEmpty
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            header
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            Divider()
            content
            Divider()
            footer
                .padding(12)
        }
        .frame(width: 540, height: 580)
        .sheet(isPresented: $showingImportSheet) {
            ImportProxyView()
                .environment(operations)
                .environment(configurationStore)
        }
        .sheet(isPresented: $showingManualAddSheet) {
            ProxyEditorView { configuration in
                operations.configurations.add(configuration)
                operations.selection.selectIfNone(configuration)
            }
        }
        .sheet(item: $configurationToEdit) { configuration in
            ProxyEditorView(configuration: configuration) { updated in
                operations.configurations.update(updated)
            }
        }
        .sheet(isPresented: $showingChainAddSheet) {
            ChainEditorView { chain in
                operations.chains.add(chain)
            }
            .environment(configurationStore)
            .environment(subscriptionStore)
        }
        .sheet(item: $chainToEdit) { chain in
            ChainEditorView(chain: chain) { updated in
                operations.chains.update(updated)
            }
            .environment(configurationStore)
            .environment(subscriptionStore)
        }
        .sheet(isPresented: $showingGroupAddSheet) {
            GroupEditorView(kind: proxyType == .servers ? .servers : .chains) { group in
                operations.groups.add(group)
            }
            .environment(configurationStore)
            .environment(chainStore)
            .environment(groupStore)
        }
        .sheet(item: $groupToEdit) { group in
            GroupEditorView(kind: group.kind, group: group) { updated in
                operations.groups.update(updated)
            }
            .environment(configurationStore)
            .environment(chainStore)
            .environment(groupStore)
        }
        .sheet(item: $subscriptionToEdit) { subscription in
            SubscriptionEditorView(subscription: subscription) { name, configurationIds in
                if name != subscription.name {
                    operations.subscriptions.rename(subscription, to: name)
                }
                operations.configurations.reorder(for: subscription.id, to: configurationIds)
            }
            .environment(configurationStore)
        }
        .sheet(isPresented: $showingReorderSheet) {
            ReorderView()
                .environment(operations)
                .environment(configurationStore)
                .environment(chainStore)
                .environment(groupStore)
                .environment(subscriptionStore)
        }
        .fileImporter(
            isPresented: $showingFileImporter,
            allowedContentTypes: [UTType(filenameExtension: "ajson") ?? .data]
        ) { result in
            importFile(result)
        }
        .alert("Update Failed", isPresented: $showingSubscriptionError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(subscriptionErrorMessage)
        }
        .alert("Import Failed", isPresented: $showingImportError) {
            Button("OK", role: .cancel) { }
        } message: {
            Text(importErrorMessage)
        }
        .alert("Not Enough Proxies", isPresented: $showingNotEnoughProxiesAlert) {
            Button("OK", role: .cancel) { }
        } message: {
            Text("A proxy chain needs at least 2 proxies.")
        }
        .onChange(of: proxyType) { _, newValue in
            AWCore.setProxiesPageProxyType(newValue.rawValue)
        }
        .onAppear { expandSelectedContainer() }
    }

    // MARK: - Header

    private var header: some View {
        HStack(spacing: 12) {
            Picker("Proxy Type", selection: $proxyType) {
                Text("Servers").tag(ProxyType.servers)
                Text("Chains").tag(ProxyType.chains)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()

            Spacer()

            Button("Test Latency", systemImage: "gauge.with.dots.needle.67percent", action: testVisibleLatencies)
                .help("Test Latency")
                .disabled(isEmpty)

            switch proxyType {
            case .servers:
                Menu {
                    Button("Import from Link…", systemImage: "link") {
                        showingImportSheet = true
                    }
                    Button("Import from File…", systemImage: "folder") {
                        showingFileImporter = true
                    }
                    Button("Enter Manually…", systemImage: "square.and.pencil") {
                        showingManualAddSheet = true
                    }
                } label: {
                    Label("Add", systemImage: "plus")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Add Proxy")
            case .chains:
                Button("Add", systemImage: "plus") {
                    if configurationStore.configurations.count < 2 {
                        showingNotEnoughProxiesAlert = true
                    } else {
                        showingChainAddSheet = true
                    }
                }
                .help("New Chain")
            }

            Menu {
                Button("New Group…", systemImage: "folder.badge.plus") {
                    showingGroupAddSheet = true
                }
                Button("Reorder…", systemImage: "arrow.up.arrow.down") {
                    showingReorderSheet = true
                }
                if proxyType == .servers, !subscriptionStore.subscriptions.isEmpty {
                    Divider()
                    Button("Update Subscriptions", systemImage: "arrow.clockwise", action: updateAllSubscriptions)
                        .disabled(!updatingSubscriptionIds.isEmpty)
                }
            } label: {
                Label("More", systemImage: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }

    private func testVisibleLatencies() {
        switch proxyType {
        case .servers:
            let liveSubscriptionIds = Set(subscriptionStore.subscriptions.map(\.id))
            let hiddenGroupMemberIds = Set(serverGroups.filter { !expandedContainerIds.contains($0.id) }.flatMap(\.memberIds))
            let visible = configurationStore.configurations.filter { configuration in
                guard let subscriptionId = configuration.subscriptionId else {
                    return !hiddenGroupMemberIds.contains(configuration.id)
                }
                return liveSubscriptionIds.contains(subscriptionId) && expandedContainerIds.contains(subscriptionId)
            }
            operations.latency.testAll(visible)
        case .chains:
            let hiddenChainIds = Set(chainGroups.filter { !expandedContainerIds.contains($0.id) }.flatMap(\.memberIds))
            operations.latency.testChains(chainStore.chains.filter { !hiddenChainIds.contains($0.id) })
        }
    }

    // MARK: - Content

    private var content: some View {
        List {
            switch proxyType {
            case .servers:
                if !standaloneItems.isEmpty {
                    Section {
                        ForEach(standaloneItems) { proxyRow($0) }
                    }
                }
                ForEach(serverGroups) { group in
                    let members = serverMembers(of: group)
                    Section {
                        if expandedContainerIds.contains(group.id) {
                            ForEach(members) { proxyRow($0, group: group) }
                        }
                    } header: {
                        groupHeader(group, count: members.count)
                    }
                }
                ForEach(subscriptionStore.subscriptions) { subscription in
                    let items = items(for: subscription)
                    Section {
                        if expandedContainerIds.contains(subscription.id) {
                            ForEach(items) { proxyRow($0) }
                        }
                    } header: {
                        subscriptionHeader(subscription, count: items.count)
                    }
                }
            case .chains:
                if !ungroupedChainItems.isEmpty {
                    Section {
                        ForEach(ungroupedChainItems) { chainRow($0) }
                    }
                }
                ForEach(chainGroups) { group in
                    let members = chainMembers(of: group)
                    Section {
                        if expandedContainerIds.contains(group.id) {
                            ForEach(members) { chainRow($0, group: group) }
                        }
                    } header: {
                        groupHeader(group, count: members.count)
                    }
                }
            }
        }
        .listStyle(.inset)
    }

    // MARK: - Containers

    private func expandSelectedContainer() {
        if let chainId = proxySelection.selectedChainId {
            if let group = groupStore.group(containing: chainId, kind: .chains) {
                expandedContainerIds.insert(group.id)
            }
        } else if let configuration = proxySelection.selectedConfiguration {
            if let subscriptionId = configuration.subscriptionId {
                expandedContainerIds.insert(subscriptionId)
            } else if let group = groupStore.group(containing: configuration.id, kind: .servers) {
                expandedContainerIds.insert(group.id)
            }
        }
    }

    private func containerHeader(
        id: UUID,
        count: Int,
        @ViewBuilder title: () -> some View,
        @ViewBuilder actions: () -> some View
    ) -> some View {
        let isExpanded = expandedContainerIds.contains(id)
        let actions = actions()
        return HStack(spacing: 6) {
            Button {
                withAnimation {
                    if isExpanded {
                        expandedContainerIds.remove(id)
                    } else {
                        expandedContainerIds.insert(id)
                    }
                }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "chevron.right")
                        .font(.caption2.weight(.bold))
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .frame(width: 10)
                    title()
                    Spacer(minLength: 0)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            Text(count, format: .number)
                .foregroundStyle(.secondary)
            Menu {
                actions
            } label: {
                Image(systemName: "ellipsis.circle")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .textCase(nil)
        .contextMenu { actions }
    }

    private func groupHeader(_ group: ProxyGroup, count: Int) -> some View {
        containerHeader(id: group.id, count: count) {
            Image(systemName: "folder")
                .frame(width: 16, height: 16)
            Text(group.name)
                .lineLimit(1)
        } actions: {
            Button("Edit…", systemImage: "pencil") {
                groupToEdit = group
            }
            Button("Delete", systemImage: "trash", role: .destructive) {
                operations.groups.delete(group)
            }
        }
    }

    private func subscriptionHeader(_ subscription: Subscription, count: Int) -> some View {
        containerHeader(id: subscription.id, count: count) {
            SubscriptionIconView(iconLight: subscription.iconLight, iconDark: subscription.iconDark)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(subscription.name)
                        .lineLimit(1)
                    if updatingSubscriptionIds.contains(subscription.id) {
                        ProgressView()
                            .controlSize(.mini)
                    }
                }
                if expandedContainerIds.contains(subscription.id) {
                    SubscriptionUsageView(subscription: subscription)
                }
            }
        } actions: {
            Button("Edit…", systemImage: "pencil") {
                subscriptionToEdit = subscription
            }
            Button("Update", systemImage: "arrow.clockwise") {
                updateSubscription(subscription)
            }
            .disabled(updatingSubscriptionIds.contains(subscription.id))
            Button("Copy Link", systemImage: "doc.on.doc") {
                copyToPasteboard(subscription.url)
            }
            Divider()
            Button("Delete", systemImage: "trash", role: .destructive) {
                operations.subscriptions.delete(subscription)
            }
        }
    }

    // MARK: - Rows

    private func configuration(_ id: UUID) -> ProxyConfiguration? {
        configurationStore.configurations.first { $0.id == id }
    }

    private func chain(_ id: UUID) -> ProxyChain? {
        chainStore.chains.first { $0.id == id }
    }

    private func proxyRow(_ item: ProxyListItem, group: ProxyGroup? = nil) -> some View {
        Button {
            if let configuration = configuration(item.id) { operations.selection.select(configuration) }
        } label: {
            HStack(spacing: 10) {
                selectionMark(item.isSelected)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .fontWeight(item.isSelected ? .semibold : .regular)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        TagBadge(text: item.protocolName, color: .blue)
                        if let networkTag = item.networkTag {
                            TagBadge(text: networkTag, color: .green)
                        }
                        if let transportLayerTag = item.transportLayerTag {
                            TagBadge(text: transportLayerTag, color: .teal)
                        }
                        if let securityLayerTag = item.securityLayerTag {
                            TagBadge(text: securityLayerTag, color: .orange)
                        }
                        if item.isVision {
                            TagBadge(text: "Vision", color: .purple)
                        }
                        if item.isMorph {
                            TagBadge(text: "Morph", color: .indigo)
                        }
                        if item.isTsumux {
                            TagBadge(text: "Tsumux", color: .pink)
                        }
                    }
                }
                Spacer()
                LatencyLabel(latency: item.latency)
                    .onTapGesture {
                        if let configuration = configuration(item.id) { operations.latency.test(configuration) }
                    }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .listRowBackground(rowBackground(item.isSelected))
        .contextMenu {
            if group == nil, item.subscriptionId == nil, !serverGroups.isEmpty {
                addToGroupMenu(item.id, groups: serverGroups)
                Divider()
            }
            if let group {
                removeFromGroupButton(item.id, group: group)
                Divider()
            }
            Button("Test Latency", systemImage: "gauge.with.dots.needle.67percent") {
                if let configuration = configuration(item.id) { operations.latency.test(configuration) }
            }
            Button("Copy Link", systemImage: "doc.on.doc") {
                if let configuration = configuration(item.id) { copyToPasteboard(configuration.toURLString()) }
            }
            Divider()
            Button("Edit…", systemImage: "pencil") {
                configurationToEdit = configuration(item.id)
            }
            Button("Delete", systemImage: "trash", role: .destructive) {
                if let configuration = configuration(item.id) { operations.configurations.delete(configuration) }
            }
        }
    }

    private func chainRow(_ item: ChainListItem, group: ProxyGroup? = nil) -> some View {
        Button {
            guard item.isValid, let chain = chain(item.id) else { return }
            operations.selection.selectChain(chain, configurations: configurationStore.configurations)
        } label: {
            HStack(spacing: 10) {
                selectionMark(item.isSelected)
                VStack(alignment: .leading, spacing: 4) {
                    Text(item.name)
                        .fontWeight(item.isSelected ? .semibold : .regular)
                        .lineLimit(1)
                    if item.isValid {
                        HStack(spacing: 4) {
                            ForEach(Array(item.proxyNames.enumerated()), id: \.offset) { index, proxyName in
                                if index > 0 {
                                    Image(systemName: "arrow.right")
                                        .font(.system(size: 8))
                                }
                                Text(proxyName)
                                    .lineLimit(1)
                            }
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    } else {
                        Text("Invalid chain — some proxies are missing")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                    Text(item.infoText)
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                        .lineLimit(1)
                }
                Spacer()
                if item.isValid {
                    LatencyLabel(latency: item.latency)
                        .onTapGesture {
                            if let chain = chain(item.id) { operations.latency.testChain(chain) }
                        }
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(item.isValid ? 1 : 0.6)
        .listRowBackground(rowBackground(item.isSelected))
        .contextMenu {
            if group == nil, !chainGroups.isEmpty {
                addToGroupMenu(item.id, groups: chainGroups)
                Divider()
            }
            if let group {
                removeFromGroupButton(item.id, group: group)
                Divider()
            }
            if item.isValid {
                Button("Test Latency", systemImage: "gauge.with.dots.needle.67percent") {
                    if let chain = chain(item.id) { operations.latency.testChain(chain) }
                }
                Divider()
            }
            Button("Edit…", systemImage: "pencil") {
                chainToEdit = chain(item.id)
            }
            Button("Delete", systemImage: "trash", role: .destructive) {
                if let chain = chain(item.id) { operations.chains.delete(chain) }
            }
        }
    }

    private func addToGroupMenu(_ memberId: UUID, groups: [ProxyGroup]) -> some View {
        Menu("Add to Group", systemImage: "folder.badge.plus") {
            ForEach(groups) { group in
                Button(group.name) {
                    operations.groups.addMember(memberId, to: group.id)
                }
            }
        }
    }

    private func removeFromGroupButton(_ memberId: UUID, group: ProxyGroup) -> some View {
        Button("Remove from Group", systemImage: "folder.badge.minus") {
            operations.groups.removeMember(memberId, from: group.id)
        }
    }

    private func selectionMark(_ isSelected: Bool) -> some View {
        Image(systemName: "checkmark")
            .font(.caption.bold())
            .foregroundStyle(.tint)
            .opacity(isSelected ? 1 : 0)
            .frame(width: 14)
    }

    private func rowBackground(_ isSelected: Bool) -> some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(isSelected ? Color.accentColor.opacity(0.12) : .clear)
            .padding(.horizontal, 4)
    }

    // MARK: - Footer

    private var footer: some View {
        HStack {
            Spacer()
            Button("Done") {
                dismiss()
            }
            .keyboardShortcut(.defaultAction)
        }
    }

    // MARK: - Import

    private func importFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            guard url.pathExtension.lowercased() == "ajson",
                  let body = String(data: try Data(contentsOf: url), encoding: .utf8) else {
                importErrorMessage = String(localized: "Invalid AJSON File.")
                showingImportError = true
                return
            }
            let document = try AJSONParser.parse(body)
            guard !document.configurations.isEmpty else {
                throw AnywhereError.subscription(.noConfigurations)
            }
            let imported = operations.configurations.importStandalone(document)
            if let first = imported.first { operations.selection.selectIfNone(first) }
        } catch {
            importErrorMessage = error.localizedDescription
            showingImportError = true
        }
    }

    // MARK: - Subscriptions

    private func updateSubscription(_ subscription: Subscription) {
        guard !updatingSubscriptionIds.contains(subscription.id) else { return }
        updatingSubscriptionIds.insert(subscription.id)
        Task {
            do {
                try await operations.subscriptions.refresh(subscription)
            } catch {
                subscriptionErrorMessage = error.localizedDescription
                showingSubscriptionError = true
            }
            updatingSubscriptionIds.remove(subscription.id)
        }
    }

    private func updateAllSubscriptions() {
        guard updatingSubscriptionIds.isEmpty else { return }
        let subscriptions = subscriptionStore.subscriptions
        updatingSubscriptionIds = Set(subscriptions.map(\.id))
        Task {
            var failures: [String] = []
            await withTaskGroup(of: (id: UUID, failure: String?).self) { group in
                for subscription in subscriptions {
                    group.addTask {
                        do {
                            try await operations.subscriptions.refresh(subscription)
                            return (subscription.id, nil)
                        } catch {
                            return (subscription.id, "\(subscription.name): \(error.localizedDescription)")
                        }
                    }
                }
                for await result in group {
                    updatingSubscriptionIds.remove(result.id)
                    if let failure = result.failure {
                        failures.append(failure)
                    }
                }
            }
            if !failures.isEmpty {
                subscriptionErrorMessage = failures.joined(separator: "\n")
                showingSubscriptionError = true
            }
        }
    }

    private func copyToPasteboard(_ string: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(string, forType: .string)
    }
}
