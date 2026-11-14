//
//  ModulesView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import UniformTypeIdentifiers
import AnywhereCore
import AnywhereData

private enum ModulesPane: Hashable {
    case module(UUID)
    case routingRuleSet(moduleId: UUID, ruleSetId: UUID)
    case mitmRuleSet(moduleId: UUID, ruleSetId: UUID)

    var moduleId: UUID {
        switch self {
        case .module(let id): id
        case .routingRuleSet(let moduleId, _): moduleId
        case .mitmRuleSet(let moduleId, _): moduleId
        }
    }
}

struct ModulesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations
    @Environment(ModuleStore.self) private var moduleStore
    @Environment(MITMRuleSetStore.self) private var mitmRuleSetStore

    @State private var selectedPane: ModulesPane?
    @State private var collapsedModules: Set<UUID> = []
    @State private var revision = 0

    @State private var draft = ModulesDraft()
    @State private var initialDraft = ModulesDraft()

    @State private var showFileImporter = false
    @State private var importError: String?

    @State private var showSubscribeAlert = false
    @State private var subscribeURL = ""
    @State private var subscribeError: String?

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(selection: $selectedPane) {
                ForEach(draft.modules) { module in
                    moduleRows(for: module)
                }
                .onMove { source, destination in
                    draft.modules.move(fromOffsets: source, toOffset: destination)
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                sidebarBar
            }
            .navigationSplitViewColumnWidth(210)
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                detailSections
            }
            .formStyle(.grouped)
            .overlay {
                if draft.modules.isEmpty {
                    ContentUnavailableView {
                        Label("No Modules", systemImage: "shippingbox")
                    }
                }
            }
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
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .onAppear { loadInitial() }
        }
        .frame(width: 680, height: 480)
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [UTType(filenameExtension: "amod") ?? .data]
        ) { result in
            handleFileImport(result)
        }
        .alert("Import Failed", isPresented: Binding(
            get: { importError != nil },
            set: { if !$0 { importError = nil } }
        )) {
            Button("OK") { importError = nil }
        } message: {
            Text(importError ?? "")
        }
        .alert("Subscribe Module", isPresented: $showSubscribeAlert) {
            TextField("Anywhere Module URL", text: $subscribeURL)
                .autocorrectionDisabled()
            Button("Subscribe") {
                subscribe(to: subscribeURL)
            }
            Button("Cancel", role: .cancel) {}
        }
        .alert("Subscription Failed", isPresented: Binding(
            get: { subscribeError != nil },
            set: { if !$0 { subscribeError = nil } }
        )) {
            Button("OK") { subscribeError = nil }
        } message: {
            Text(subscribeError ?? "")
        }
    }

    // MARK: - Sidebar

    @ViewBuilder
    private func moduleRows(for module: ModuleDraft) -> some View {
        if module.ruleSetCount == 0 {
            moduleLabel(for: module)
        } else {
            DisclosureGroup(isExpanded: isExpanded(module.id)) {
                ForEach(module.routingRuleSets) { ruleSet in
                    Label(ruleSet.name(fallback: String(localized: "Rule Set")), systemImage: "arrow.triangle.branch")
                        .lineLimit(1)
                        .tag(ModulesPane.routingRuleSet(moduleId: module.id, ruleSetId: ruleSet.id))
                }
                ForEach(module.module.mitmRuleSets) { ruleSet in
                    Label(ruleSet.name, systemImage: "key.horizontal")
                        .lineLimit(1)
                        .tag(ModulesPane.mitmRuleSet(moduleId: module.id, ruleSetId: ruleSet.id))
                }
            } label: {
                moduleLabel(for: module)
            }
        }
    }

    private func moduleLabel(for module: ModuleDraft) -> some View {
        HStack(spacing: 10) {
            ModuleIconView(iconLight: module.module.iconLight, iconDark: module.module.iconDark)
            Text(module.name(fallback: String(localized: "Module")))
                .lineLimit(1)
        }
        .tag(ModulesPane.module(module.id))
        .contextMenu {
            Button("Delete", role: .destructive) {
                remove(.module(module.id))
            }
        }
    }

    private func isExpanded(_ moduleId: UUID) -> Binding<Bool> {
        Binding {
            !collapsedModules.contains(moduleId)
        } set: { isExpanded in
            if isExpanded {
                collapsedModules.remove(moduleId)
            } else {
                collapsedModules.insert(moduleId)
            }
        }
    }

    private var sidebarBar: some View {
        HStack(spacing: 2) {
            Menu {
                Button("Add Module", systemImage: "plus") {
                    add(Module(name: String(localized: "Module")))
                }
                Button("Import Module", systemImage: "square.and.arrow.down") {
                    importError = nil
                    showFileImporter = true
                }
                Button("Subscribe Module", systemImage: "link") {
                    subscribeURL = ""
                    showSubscribeAlert = true
                }
                if let module = selectedModule?.wrappedValue, !module.isSubscribed, module.ruleSetCount < Module.maxRuleSetCount {
                    Divider()
                    Button("Add Routing Rule Set", systemImage: "plus") {
                        addRoutingRuleSet(to: module.id)
                    }
                    Button("Add MITM Rule Set", systemImage: "plus") {
                        addMITMRuleSet(to: module.id)
                    }
                }
            } label: {
                Label("Add", systemImage: "plus")
                    .labelStyle(.iconOnly)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            Button {
                if let selectedPane {
                    remove(selectedPane)
                }
            } label: {
                Label("Delete", systemImage: "minus")
                    .labelStyle(.iconOnly)
                    .frame(width: 24, height: 22)
                    .contentShape(.rect)
            }
            .disabled(!canRemoveSelection)
            Spacer()
        }
        .font(.system(size: 12, weight: .semibold))
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var canRemoveSelection: Bool {
        switch selectedPane {
        case .module: selectedModule != nil
        case .routingRuleSet, .mitmRuleSet: selectedModule?.wrappedValue.isSubscribed == false
        case nil: false
        }
    }

    // MARK: - Detail

    @ViewBuilder
    private var detailSections: some View {
        if let module = selectedModule {
            switch selectedPane {
            case .routingRuleSet(_, let ruleSetId):
                if let ruleSet = routingRuleSet(ruleSetId, in: module) {
                    CustomRuleSetDetailView(
                        name: ruleSet.name,
                        rules: ruleSet.ruleDrafts,
                        assignment: assignment(for: ruleSetId),
                        isNameDisabled: module.wrappedValue.isSubscribed,
                        isReadOnly: module.wrappedValue.isSubscribed
                    )
                    .id(ruleSetId)
                }
            case .mitmRuleSet(_, let ruleSetId):
                if let ruleSet = mitmRuleSet(ruleSetId, in: module) {
                    MITMRuleSetDetailView(
                        name: ruleSet.name,
                        isEnabled: ruleSet.enabled,
                        domainSuffixes: ruleSet.domainSuffixes,
                        rules: ruleSet.rules,
                        isNameDisabled: isStored(mitmRuleSet: ruleSetId, in: module.wrappedValue.id),
                        isReadOnly: module.wrappedValue.isSubscribed,
                        showsMITMDisabledNote: !mitmRuleSetStore.isEnabled
                    )
                    .id([ruleSetId.uuidString, String(revision)])
                }
            case .module, nil:
                ModuleDetailView(
                    draft: module,
                    update: isStored(module.wrappedValue.id) ? { try await update(module.wrappedValue.id) } : nil
                )
                .id(module.wrappedValue.id)
            }
        }
    }

    private var selectedModule: Binding<ModuleDraft>? {
        guard let id = selectedPane?.moduleId,
              let current = draft.modules.first(where: { $0.id == id }) else { return nil }
        return Binding {
            draft.modules.first { $0.id == id } ?? current
        } set: { newValue in
            guard let index = draft.modules.firstIndex(where: { $0.id == id }) else { return }
            draft.modules[index] = newValue
        }
    }

    private func routingRuleSet(_ id: UUID, in module: Binding<ModuleDraft>) -> Binding<ModuleRoutingRuleSetDraft>? {
        guard let current = module.wrappedValue.routingRuleSets.first(where: { $0.id == id }) else { return nil }
        return Binding {
            module.wrappedValue.routingRuleSets.first { $0.id == id } ?? current
        } set: { newValue in
            guard let index = module.wrappedValue.routingRuleSets.firstIndex(where: { $0.id == id }) else { return }
            module.wrappedValue.routingRuleSets[index] = newValue
        }
    }

    private func mitmRuleSet(_ id: UUID, in module: Binding<ModuleDraft>) -> Binding<ModuleMITMRuleSet>? {
        guard let current = module.wrappedValue.module.mitmRuleSet(id: id) else { return nil }
        return Binding {
            module.wrappedValue.module.mitmRuleSet(id: id) ?? current
        } set: { newValue in
            guard let index = module.wrappedValue.module.mitmRuleSets.firstIndex(where: { $0.id == id }) else { return }
            module.wrappedValue.module.mitmRuleSets[index] = newValue
        }
    }

    private func assignment(for ruleSetId: UUID) -> Binding<String?> {
        Binding {
            draft.assignments[ruleSetId.uuidString]
        } set: { newValue in
            draft.assignments[ruleSetId.uuidString] = newValue
        }
    }

    private func isStored(_ moduleId: UUID) -> Bool {
        initialDraft.modules.contains { $0.id == moduleId }
    }

    private func isStored(mitmRuleSet ruleSetId: UUID, in moduleId: UUID) -> Bool {
        initialDraft.modules.first { $0.id == moduleId }?.module.mitmRuleSet(id: ruleSetId) != nil
    }

    // MARK: - Editing

    private func add(_ module: Module, routingSeeds: [UUID: String] = [:]) {
        draft.modules.append(ModuleDraft(module))
        for (ruleSetId, assignment) in routingSeeds where module.routingRuleSet(id: ruleSetId) != nil {
            draft.assignments[ruleSetId.uuidString] = assignment
        }
        selectedPane = .module(module.id)
    }

    private func addRoutingRuleSet(to moduleId: UUID) {
        guard let index = draft.modules.firstIndex(where: { $0.id == moduleId }) else { return }
        let ruleSet = ModuleRoutingRuleSet(name: String(localized: "Rule Set"))
        draft.modules[index].routingRuleSets.append(ModuleRoutingRuleSetDraft(ruleSet))
        collapsedModules.remove(moduleId)
        selectedPane = .routingRuleSet(moduleId: moduleId, ruleSetId: ruleSet.id)
    }

    private func addMITMRuleSet(to moduleId: UUID) {
        guard let index = draft.modules.firstIndex(where: { $0.id == moduleId }) else { return }
        let ruleSet = ModuleMITMRuleSet(name: String(localized: "Rule Set"))
        draft.modules[index].module.mitmRuleSets.append(ruleSet)
        collapsedModules.remove(moduleId)
        selectedPane = .mitmRuleSet(moduleId: moduleId, ruleSetId: ruleSet.id)
    }

    private func remove(_ pane: ModulesPane) {
        guard let index = draft.modules.firstIndex(where: { $0.id == pane.moduleId }) else { return }
        switch pane {
        case .module(let id):
            for ruleSet in draft.modules[index].routingRuleSets {
                draft.assignments[ruleSet.id.uuidString] = nil
            }
            draft.modules.remove(at: index)
            if selectedPane?.moduleId == id {
                selectedPane = draft.modules.first.map { .module($0.id) }
            }
        case .routingRuleSet(let moduleId, let ruleSetId):
            guard !draft.modules[index].isSubscribed else { return }
            draft.modules[index].routingRuleSets.removeAll { $0.id == ruleSetId }
            draft.assignments[ruleSetId.uuidString] = nil
            if selectedPane == pane {
                selectedPane = .module(moduleId)
            }
        case .mitmRuleSet(let moduleId, let ruleSetId):
            guard !draft.modules[index].isSubscribed else { return }
            draft.modules[index].module.mitmRuleSets.removeAll { $0.id == ruleSetId }
            if selectedPane == pane {
                selectedPane = .module(moduleId)
            }
        }
    }

    private func update(_ moduleId: UUID) async throws {
        let updated = try await operations.modules.refresh(id: moduleId)
        let assignments = moduleStore.routingRuleSetAssignments
        initialDraft.replaceModule(with: updated, storedAssignments: assignments, keepingEdits: false)
        draft.replaceModule(with: updated, storedAssignments: assignments, keepingEdits: true)
        revision += 1
        if let selectedPane, selectedPane.moduleId == moduleId, selectedModule != nil {
            switch selectedPane {
            case .module:
                break
            case .routingRuleSet(_, let ruleSetId):
                if updated.routingRuleSet(id: ruleSetId) == nil { self.selectedPane = .module(moduleId) }
            case .mitmRuleSet(_, let ruleSetId):
                if updated.mitmRuleSet(id: ruleSetId) == nil { self.selectedPane = .module(moduleId) }
            }
        }
    }

    // MARK: - Import

    private func handleFileImport(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            guard url.pathExtension.lowercased() == "amod" else {
                importError = String(localized: "Invalid Anywhere Module File.")
                return
            }
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            guard let body = String(data: data, encoding: .utf8) else {
                importError = String(localized: "Unknown content.")
                return
            }
            let base = url.deletingPathExtension().lastPathComponent
            let made = try ModuleOperations.makeModule(from: body, fallbackName: base.isEmpty ? "Imported" : base)
            add(made.module, routingSeeds: made.routingSeeds)
        } catch {
            importError = error.localizedDescription
        }
    }

    private func subscribe(to rawValue: String) {
        guard let url = Module.validSubscriptionURL(from: rawValue) else {
            subscribeError = String(localized: "Invalid Anywhere Module URL.")
            return
        }
        Task {
            do {
                let body = try await ModuleOperations.fetchBody(from: url)
                let made = try ModuleOperations.makeModule(
                    from: body,
                    fallbackName: ModuleOperations.fallbackName(for: url),
                    subscriptionURL: url
                )
                add(made.module, routingSeeds: made.routingSeeds)
            } catch {
                subscribeError = error.localizedDescription
            }
        }
    }

    // MARK: - Persistence

    private func loadInitial() {
        draft = ModulesDraft(store: moduleStore)
        initialDraft = draft
        selectedPane = draft.modules.first.map { .module($0.id) }
    }

    private func save() {
        guard draft != initialDraft else { return }
        draft.store(changesFrom: initialDraft, in: moduleStore, using: operations.modules)
    }
}
