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

private enum SidebarItem: Hashable {
    case servers
    case chains
    case group(UUID)
    case subscription(UUID)
}

private struct ServerSection: Identifiable {
    let id: String
    var group: ProxyGroup?
    var subscription: Subscription?
    let items: [ProxyListItem]
}

private struct ChainSection: Identifiable {
    let id: String
    var group: ProxyGroup?
    let items: [ChainListItem]
}

struct ProxiesView: View {
    static let windowID = "proxies"

    private static let chainSymbol = "point.bottomleft.forward.to.point.topright.scurvepath"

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

    @State private var sidebarSelection: SidebarItem? = AWCore.getProxiesPageProxyType() == "chains" ? .chains : .servers
    @State private var searchText = ""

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

    private var listedServerCount: Int {
        let subscriptionIds = Set(subscriptionStore.subscriptions.map(\.id))
        return coordinator.models.count { $0.subscriptionId.map(subscriptionIds.contains) ?? true }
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

    // MARK: - Current Selection

    private var activeItem: SidebarItem {
        switch sidebarSelection {
        case .group(let id)? where activeGroup(id) == nil: .servers
        case .subscription(let id)? where activeSubscription(id) == nil: .servers
        case let item?: item
        case nil: .servers
        }
    }

    private func activeGroup(_ id: UUID) -> ProxyGroup? {
        serverGroups.first { $0.id == id } ?? chainGroups.first { $0.id == id }
    }

    private func activeSubscription(_ id: UUID) -> Subscription? {
        subscriptionStore.subscriptions.first { $0.id == id }
    }

    private var currentGroup: ProxyGroup? {
        if case .group(let id) = activeItem { activeGroup(id) } else { nil }
    }

    private var currentSubscription: Subscription? {
        if case .subscription(let id) = activeItem { activeSubscription(id) } else { nil }
    }

    private var showsChains: Bool {
        switch activeItem {
        case .chains: true
        case .group: currentGroup?.kind == .chains
        case .servers, .subscription: false
        }
    }

    private var isOverview: Bool {
        activeItem == .servers || activeItem == .chains
    }

    private var query: String {
        searchText.trimmingCharacters(in: .whitespaces)
    }

    private func matching(_ items: [ProxyListItem]) -> [ProxyListItem] {
        let query = query
        guard !query.isEmpty else { return items }
        return items.filter {
            $0.name.localizedCaseInsensitiveContains(query) || $0.protocolName.localizedCaseInsensitiveContains(query)
        }
    }

    private func matching(_ items: [ChainListItem]) -> [ChainListItem] {
        let query = query
        guard !query.isEmpty else { return items }
        return items.filter { $0.name.localizedCaseInsensitiveContains(query) }
    }

    private var serverSections: [ServerSection] {
        let sections: [ServerSection] = switch activeItem {
        case .servers:
            [ServerSection(id: "standalone", items: matching(standaloneItems))]
            + serverGroups.map {
                ServerSection(id: $0.id.uuidString, group: $0, items: matching(serverMembers(of: $0)))
            }
            + subscriptionStore.subscriptions.map {
                ServerSection(id: $0.id.uuidString, subscription: $0, items: matching(items(for: $0)))
            }
        case .group:
            currentGroup.map {
                [ServerSection(id: $0.id.uuidString, group: $0, items: matching(serverMembers(of: $0)))]
            } ?? []
        case .subscription:
            currentSubscription.map {
                [ServerSection(id: $0.id.uuidString, subscription: $0, items: matching(items(for: $0)))]
            } ?? []
        case .chains:
            []
        }
        return sections.filter { !$0.items.isEmpty }
    }

    private var chainSections: [ChainSection] {
        let sections: [ChainSection] = switch activeItem {
        case .chains:
            [ChainSection(id: "ungrouped", items: matching(ungroupedChainItems))]
            + chainGroups.map {
                ChainSection(id: $0.id.uuidString, group: $0, items: matching(chainMembers(of: $0)))
            }
        case .group:
            currentGroup.map {
                [ChainSection(id: $0.id.uuidString, group: $0, items: matching(chainMembers(of: $0)))]
            } ?? []
        case .servers, .subscription:
            []
        }
        return sections.filter { !$0.items.isEmpty }
    }

    private var title: String {
        switch activeItem {
        case .servers: String(localized: "Servers")
        case .chains: String(localized: "Chains")
        case .group: currentGroup?.name ?? ""
        case .subscription: currentSubscription?.name ?? ""
        }
    }

    private var subtitle: String {
        guard !showsChains else { return "" }
        let count = serverSections.reduce(0) { $0 + $1.items.count }
        return String(localized: "\(count) proxies")
    }

    var body: some View {
        NavigationSplitView {
            sidebar
                .navigationSplitViewColumnWidth(min: 180, ideal: 210, max: 280)
        } detail: {
            detail
                .navigationTitle(title)
                .navigationSubtitle(subtitle)
                .toolbar { toolbar }
        }
        .searchable(text: $searchText, placement: .toolbar)
        .frame(minWidth: 660, minHeight: 400)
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
            GroupEditorView(kind: showsChains ? .chains : .servers) { group in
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
        .onChange(of: showsChains) { _, showsChains in
            AWCore.setProxiesPageProxyType(showsChains ? "chains" : "servers")
        }
    }

    // MARK: - Sidebar

    private var sidebar: some View {
        List(selection: $sidebarSelection) {
            Section {
                Label("Servers", systemImage: "server.rack")
                    .badge(listedServerCount)
                    .tag(SidebarItem.servers)
                Label("Chains", systemImage: Self.chainSymbol)
                    .badge(chainStore.chains.count)
                    .tag(SidebarItem.chains)
            }
            if !serverGroups.isEmpty {
                Section("Server Groups") {
                    ForEach(serverGroups) { group in
                        groupSidebarRow(group, count: serverMembers(of: group).count)
                    }
                }
            }
            if !chainGroups.isEmpty {
                Section("Chain Groups") {
                    ForEach(chainGroups) { group in
                        groupSidebarRow(group, count: chainMembers(of: group).count)
                    }
                }
            }
            if !subscriptionStore.subscriptions.isEmpty {
                Section("Subscriptions") {
                    ForEach(subscriptionStore.subscriptions) { subscription in
                        subscriptionSidebarRow(subscription)
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    private func groupSidebarRow(_ group: ProxyGroup, count: Int) -> some View {
        Label(group.name, systemImage: "folder")
            .lineLimit(1)
            .badge(count)
            .tag(SidebarItem.group(group.id))
            .contextMenu { groupActions(group) }
    }

    private func subscriptionSidebarRow(_ subscription: Subscription) -> some View {
        Label {
            HStack(spacing: 6) {
                Text(subscription.name)
                    .lineLimit(1)
                if updatingSubscriptionIds.contains(subscription.id) {
                    ProgressView()
                        .controlSize(.mini)
                }
            }
        } icon: {
            SubscriptionIconView(iconLight: subscription.iconLight, iconDark: subscription.iconDark)
        }
        .badge(items(for: subscription).count)
        .tag(SidebarItem.subscription(subscription.id))
        .contextMenu { subscriptionActions(subscription) }
    }

    @ViewBuilder
    private func groupActions(_ group: ProxyGroup) -> some View {
        Button("Edit…", systemImage: "pencil") {
            groupToEdit = group
        }
        Button("Delete", systemImage: "trash", role: .destructive) {
            operations.groups.delete(group)
        }
    }

    @ViewBuilder
    private func subscriptionActions(_ subscription: Subscription) -> some View {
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

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbar: some ToolbarContent {
        ToolbarItem {
            Button("Test Latency", systemImage: "gauge.with.dots.needle.67percent", action: testVisibleLatencies)
                .help("Test Latency")
                .disabled(serverSections.isEmpty && chainSections.isEmpty)
        }
        ToolbarItem {
            Menu("Add", systemImage: "plus") {
                Button("Import from Link…", systemImage: "link") {
                    showingImportSheet = true
                }
                Button("Import from File…", systemImage: "folder") {
                    showingFileImporter = true
                }
                Button("Enter Manually…", systemImage: "square.and.pencil") {
                    showingManualAddSheet = true
                }
                Divider()
                Button("New Chain…", systemImage: Self.chainSymbol, action: addChain)
                Button("New Group…", systemImage: "folder.badge.plus") {
                    showingGroupAddSheet = true
                }
            }
            .menuIndicator(.hidden)
            .help("Add")
        }
        ToolbarItem {
            Menu("More", systemImage: "ellipsis") {
                if let currentGroup {
                    groupActions(currentGroup)
                    Divider()
                }
                if let currentSubscription {
                    subscriptionActions(currentSubscription)
                    Divider()
                }
                Button("Reorder…", systemImage: "arrow.up.arrow.down") {
                    showingReorderSheet = true
                }
                if !subscriptionStore.subscriptions.isEmpty {
                    Button("Update Subscriptions", systemImage: "arrow.clockwise", action: updateAllSubscriptions)
                        .disabled(!updatingSubscriptionIds.isEmpty)
                }
            }
            .menuIndicator(.hidden)
            .help("More")
        }
    }

    private func addChain() {
        if configurationStore.configurations.count < 2 {
            showingNotEnoughProxiesAlert = true
        } else {
            showingChainAddSheet = true
        }
    }

    private func testVisibleLatencies() {
        if showsChains {
            let visible = Set(chainSections.flatMap(\.items).map(\.id))
            operations.latency.testChains(chainStore.chains.filter { visible.contains($0.id) })
        } else {
            let visible = Set(serverSections.flatMap(\.items).map(\.id))
            operations.latency.testAll(configurationStore.configurations.filter { visible.contains($0.id) })
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detail: some View {
        if showsChains {
            let sections = chainSections
            if sections.isEmpty {
                emptyState
            } else {
                cardGrid(minimumCardWidth: 260) {
                    ForEach(sections) { section in
                        Section {
                            ForEach(section.items) { chainCard($0, group: section.group) }
                        } header: {
                            if isOverview, let group = section.group {
                                groupSectionHeader(group, count: section.items.count)
                            }
                        }
                    }
                }
            }
        } else {
            let sections = serverSections
            if sections.isEmpty {
                emptyState
            } else {
                cardGrid(minimumCardWidth: 200) {
                    ForEach(sections) { section in
                        Section {
                            ForEach(section.items) { proxyCard($0, group: section.group) }
                        } header: {
                            serverSectionHeader(section)
                        }
                    }
                }
            }
        }
    }

    private func cardGrid(minimumCardWidth: CGFloat, @ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: minimumCardWidth, maximum: 360), spacing: 10)],
                alignment: .leading,
                spacing: 10,
                content: content
            )
            .padding(16)
        }
    }

    @ViewBuilder
    private func serverSectionHeader(_ section: ServerSection) -> some View {
        if isOverview {
            if let group = section.group {
                groupSectionHeader(group, count: section.items.count)
            } else if let subscription = section.subscription {
                sectionHeader(target: .subscription(subscription.id), name: subscription.name, count: section.items.count) {
                    SubscriptionIconView(iconLight: subscription.iconLight, iconDark: subscription.iconDark)
                } accessory: {
                    subscriptionStatus(subscription)
                }
            }
        } else if let subscription = section.subscription, subscription.showsStatus(isUpdating: updatingSubscriptionIds.contains(subscription.id)) {
            HStack {
                subscriptionStatus(subscription)
                Spacer(minLength: 0)
            }
        }
    }

    private func groupSectionHeader(_ group: ProxyGroup, count: Int) -> some View {
        sectionHeader(target: .group(group.id), name: group.name, count: count) {
            Image(systemName: "folder")
                .frame(width: 16, height: 16)
        } accessory: {
            EmptyView()
        }
    }

    private func sectionHeader(
        target: SidebarItem,
        name: String,
        count: Int,
        @ViewBuilder icon: () -> some View,
        @ViewBuilder accessory: () -> some View
    ) -> some View {
        HStack(spacing: 8) {
            Button {
                sidebarSelection = target
            } label: {
                HStack(spacing: 6) {
                    icon()
                        .foregroundStyle(.secondary)
                    Text(name)
                        .font(.headline)
                        .lineLimit(1)
                    Text(count, format: .number)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                    Image(systemName: "chevron.right")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            Spacer(minLength: 0)
            accessory()
        }
        .padding(.top, 10)
    }

    private func subscriptionStatus(_ subscription: Subscription) -> some View {
        HStack(spacing: 8) {
            if updatingSubscriptionIds.contains(subscription.id) {
                ProgressView()
                    .controlSize(.mini)
            }
            SubscriptionUsageView(subscription: subscription)
        }
    }

    @ViewBuilder
    private var emptyState: some View {
        if !query.isEmpty {
            ContentUnavailableView.search(text: query)
        } else if let group = currentGroup {
            ContentUnavailableView {
                Label(group.name, systemImage: "folder")
            } actions: {
                Button("Edit…") {
                    groupToEdit = group
                }
            }
        } else if showsChains {
            ContentUnavailableView {
                Label("Chains", systemImage: Self.chainSymbol)
            } description: {
                Text("A proxy chain needs at least 2 proxies.")
            } actions: {
                Button("New Chain…", action: addChain)
            }
        } else {
            ContentUnavailableView {
                Label("No Proxies", systemImage: "server.rack")
            } description: {
                Text("Supports proxy, subscription and Clash links")
            } actions: {
                Button("Import from Link…") {
                    showingImportSheet = true
                }
            }
        }
    }

    // MARK: - Cards

    private func configuration(_ id: UUID) -> ProxyConfiguration? {
        configurationStore.configurations.first { $0.id == id }
    }

    private func chain(_ id: UUID) -> ProxyChain? {
        chainStore.chains.first { $0.id == id }
    }

    private func proxyCard(_ item: ProxyListItem, group: ProxyGroup?) -> some View {
        ProxyCard(item: item) {
            if let configuration = configuration(item.id) { operations.selection.select(configuration) }
        } testLatency: {
            if let configuration = configuration(item.id) { operations.latency.test(configuration) }
        }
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

    private func chainCard(_ item: ChainListItem, group: ProxyGroup?) -> some View {
        ChainCard(item: item) {
            guard item.isValid, let chain = chain(item.id) else { return }
            operations.selection.selectChain(chain, configurations: configurationStore.configurations)
        } testLatency: {
            if let chain = chain(item.id) { operations.latency.testChain(chain) }
        }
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

private extension Subscription {
    func showsStatus(isUpdating: Bool) -> Bool {
        isUpdating || upload != nil || download != nil || (total ?? 0) > 0 || expire != nil
    }
}

// MARK: - Cards

private struct ProxyCard: View {
    let item: ProxyListItem
    let select: () -> Void
    let testLatency: () -> Void

    private var details: String {
        var parts = [item.protocolName]
        if let networkTag = item.networkTag { parts.append(networkTag) }
        if let transportLayerTag = item.transportLayerTag { parts.append(transportLayerTag) }
        if let securityLayerTag = item.securityLayerTag { parts.append(securityLayerTag) }
        if item.isVision { parts.append("Vision") }
        if item.isMorph { parts.append(String(localized: "Morph")) }
        if item.isTsumux { parts.append("Tsumux") }
        return parts.joined(separator: " · ")
    }

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 6) {
                CardTitle(name: item.name, isSelected: item.isSelected)
                HStack(spacing: 6) {
                    Text(details)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    LatencyLabel(latency: item.latency)
                        .onTapGesture(perform: testLatency)
                }
                .frame(height: 16)
            }
            .modifier(CardStyle(isSelected: item.isSelected))
        }
        .buttonStyle(.plain)
        .help(item.name)
    }
}

private struct ChainCard: View {
    let item: ChainListItem
    let select: () -> Void
    let testLatency: () -> Void

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 6) {
                CardTitle(name: item.name, isSelected: item.isSelected)
                HStack(spacing: 6) {
                    if item.isValid {
                        Text(item.proxyNames.joined(separator: " → "))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    } else {
                        Text("Invalid chain — some proxies are missing")
                            .font(.caption)
                            .foregroundStyle(.red)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 0)
                    if item.isValid {
                        LatencyLabel(latency: item.latency)
                            .onTapGesture(perform: testLatency)
                    }
                }
                .frame(height: 16)
                Text(item.infoText)
                    .font(.caption2)
                    .foregroundStyle(.tertiary)
                    .lineLimit(1)
            }
            .modifier(CardStyle(isSelected: item.isSelected))
        }
        .buttonStyle(.plain)
        .opacity(item.isValid ? 1 : 0.6)
        .help(item.name)
    }
}

private struct CardTitle: View {
    let name: String
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 6) {
            Text(name)
                .font(.body.weight(.medium))
                .lineLimit(1)
            Spacer(minLength: 0)
            Image(systemName: "checkmark.circle.fill")
                .foregroundStyle(.tint)
                .opacity(isSelected ? 1 : 0)
                .accessibilityHidden(!isSelected)
                .accessibilityLabel("Selected")
        }
    }
}

private struct CardStyle: ViewModifier {
    private static let shape = RoundedRectangle(cornerRadius: 12, style: .continuous)

    let isSelected: Bool

    @State private var isHovered = false

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(fill, in: Self.shape)
            .overlay {
                Self.shape.strokeBorder(
                    isSelected ? AnyShapeStyle(.tint) : AnyShapeStyle(.primary.opacity(0.08)),
                    lineWidth: isSelected ? 1.5 : 1
                )
            }
            .contentShape(Self.shape)
            .onHover { isHovered = $0 }
    }

    private var fill: AnyShapeStyle {
        if isSelected {
            AnyShapeStyle(.tint.opacity(0.12))
        } else {
            AnyShapeStyle(.primary.opacity(isHovered ? 0.08 : 0.04))
        }
    }
}
