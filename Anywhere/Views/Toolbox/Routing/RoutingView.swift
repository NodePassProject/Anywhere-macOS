//
//  RoutingView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import UniformTypeIdentifiers
import AnywhereCore
import AnywhereData

private enum RoutingPane: Hashable {
    case general
    case ruleSet(UUID)
}

struct RoutingView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations
    @Environment(RoutingRuleSetStore.self) private var routingRuleSetStore

    @State private var selectedPane = RoutingPane.general

    @State private var draft = RoutingDraft()
    @State private var initialDraft = RoutingDraft()

    @State private var showFileImporter = false
    @State private var importError: String?

    @State private var showSubscribeAlert = false
    @State private var subscribeURL = ""
    @State private var subscribeError: String?

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(selection: $selectedPane) {
                TextWithColorfulIcon(title: "Routing", systemName: "arrow.triangle.branch", foregroundStyle: .white, backgroundStyle: Color.purple.gradient)
                    .tag(RoutingPane.general)
                if !draft.ruleSets.isEmpty {
                    Section("Rule Sets") {
                        ForEach(draft.ruleSets) { ruleSet in
                            HStack(spacing: 10) {
                                RuleSetIconView(iconLight: ruleSet.ruleSet.iconLight, iconDark: ruleSet.ruleSet.iconDark)
                                Text(ruleSet.name(fallback: String(localized: "Rule Set")))
                                    .lineLimit(1)
                            }
                            .tag(RoutingPane.ruleSet(ruleSet.id))
                            .contextMenu {
                                Button("Delete", role: .destructive) {
                                    removeRuleSet(ruleSet.id)
                                }
                            }
                        }
                        .onMove { source, destination in
                            draft.ruleSets.move(fromOffsets: source, toOffset: destination)
                        }
                    }
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) {
                sidebarBar
            }
            .sheetSplitViewSidebarWidth()
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                if let ruleSet = selectedRuleSet {
                    CustomRuleSetDetailView(
                        name: ruleSet.ruleSet.name,
                        rules: ruleSet.ruleDrafts,
                        assignment: assignment(for: ruleSet.wrappedValue.id.uuidString),
                        isReadOnly: ruleSet.wrappedValue.isSubscribed,
                        isAssignmentDisabled: draft.isGlobalMode,
                        subscriptionURL: ruleSet.wrappedValue.ruleSet.subscriptionURL,
                        update: { try await update(ruleSet) }
                    )
                    .id(ruleSet.wrappedValue.id)
                } else {
                    generalSections
                }
            }
            .formStyle(.grouped)
            .sheetSplitViewDetailWidth()
            .toolbar {
                if selectedRuleSet == nil {
                    ToolbarItem {
                        Button("Reset Assignments") {
                            draft.resetAssignments()
                        }
                        .disabled(!draft.hasAssignments)
                    }
                }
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
        .sheetSplitViewFrame()
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [UTType(filenameExtension: "arrs") ?? .data]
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
        .alert("Subscribe Rule Set", isPresented: $showSubscribeAlert) {
            TextField("Anywhere Routing Rule Set URL", text: $subscribeURL)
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

    private var sidebarBar: some View {
        HStack(spacing: 2) {
            Menu {
                Button("Add Rule Set", systemImage: "plus") {
                    addRuleSet(CustomRoutingRuleSet(name: String(localized: "Rule Set")))
                }
                Button("Import Rule Set", systemImage: "square.and.arrow.down") {
                    importError = nil
                    showFileImporter = true
                }
                Button("Subscribe Rule Set", systemImage: "link") {
                    subscribeURL = ""
                    showSubscribeAlert = true
                }
            } label: {
                Label("Add", systemImage: "plus")
                    .labelStyle(.iconOnly)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            Button {
                if case .ruleSet(let id) = selectedPane {
                    removeRuleSet(id)
                }
            } label: {
                Label("Delete", systemImage: "minus")
                    .labelStyle(.iconOnly)
                    .frame(width: 24, height: 22)
                    .contentShape(.rect)
            }
            .disabled(selectedRuleSet == nil)
            Spacer()
        }
        .font(.system(size: 12, weight: .semibold))
        .buttonStyle(.borderless)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var selectedRuleSet: Binding<RoutingRuleSetDraft>? {
        guard case .ruleSet(let id) = selectedPane,
              let current = draft.ruleSets.first(where: { $0.id == id }) else { return nil }
        return Binding {
            draft.ruleSets.first { $0.id == id } ?? current
        } set: { newValue in
            guard let index = draft.ruleSets.firstIndex(where: { $0.id == id }) else { return }
            draft.ruleSets[index] = newValue
        }
    }

    private func update(_ ruleSet: Binding<RoutingRuleSetDraft>) async throws {
        guard let url = ruleSet.wrappedValue.ruleSet.subscriptionURL else { return }
        let parsed = try await RoutingRuleSetLoader.fetch(url)
        if parsed.rules != ruleSet.wrappedValue.rules {
            ruleSet.wrappedValue.ruleDrafts = RoutingRuleSetDraft.drafts(for: parsed.rules)
        }
        ruleSet.wrappedValue.ruleSet.iconLight = parsed.iconLight
        ruleSet.wrappedValue.ruleSet.iconDark = parsed.iconDark
    }

    private func addRuleSet(_ ruleSet: CustomRoutingRuleSet, assignment: String? = nil) {
        draft.ruleSets.append(RoutingRuleSetDraft(ruleSet))
        draft.assignments[ruleSet.id.uuidString] = assignment
        selectedPane = .ruleSet(ruleSet.id)
    }

    private func removeRuleSet(_ id: UUID) {
        draft.ruleSets.removeAll { $0.id == id }
        draft.assignments[id.uuidString] = nil
        if selectedPane == .ruleSet(id) {
            selectedPane = .general
        }
    }

    // MARK: - General

    @ViewBuilder
    private var generalSections: some View {
        Section {
            Toggle(isOn: $draft.isGlobalMode) {
                TextWithColorfulIcon(title: "Global Mode", systemName: "arrow.triangle.merge", foregroundStyle: .white, backgroundStyle: Color.orange.gradient)
            }
            Picker(selection: $draft.bypassCountryCode) {
                Text("Disable").tag("")
                ForEach(CountryBypassCatalog.shared.supportedCountryCodes, id: \.self) { code in
                    Text(countryLabel(for: code)).tag(code)
                }
            } label: {
                TextWithColorfulIcon(title: "Country Bypass", systemName: "globe.americas.fill", foregroundStyle: .white, backgroundStyle: Color.blue.gradient)
            }
            .disabled(draft.isGlobalMode)
        }
        Section {
            ForEach(routingRuleSetStore.builtInServiceRuleSets.filter { !$0.isCustom }) { ruleSet in
                LabeledContent {
                    AssignmentMenuButton(selection: assignment(for: ruleSet.id))
                } label: {
                    HStack(spacing: 10) {
                        AppIconView(ruleSet.name)
                        Text(ruleSet.name)
                    }
                }
            }
        }
        .disabled(draft.isGlobalMode)
        if !draft.ruleSets.isEmpty {
            Section {
                ForEach(draft.ruleSets) { ruleSet in
                    LabeledContent {
                        AssignmentMenuButton(selection: assignment(for: ruleSet.id.uuidString))
                    } label: {
                        HStack(spacing: 10) {
                            RuleSetIconView(iconLight: ruleSet.ruleSet.iconLight, iconDark: ruleSet.ruleSet.iconDark)
                            Text(ruleSet.name(fallback: String(localized: "Rule Set")))
                                .lineLimit(1)
                        }
                    }
                }
            }
            .disabled(draft.isGlobalMode)
        }
    }

    private func assignment(for ruleSetId: String) -> Binding<String?> {
        Binding {
            draft.assignments[ruleSetId]
        } set: { newValue in
            draft.assignments[ruleSetId] = newValue
        }
    }

    private func flag(for countryCode: String) -> String {
        String(countryCode.unicodeScalars.compactMap {
            UnicodeScalar(127397 + $0.value)
        }.map(Character.init))
    }

    private func countryLabel(for code: String) -> String {
        let name = Locale.current.localizedString(forRegionCode: code) ?? code
        return "\(flag(for: code)) \(name)"
    }

    // MARK: - Import

    private func handleFileImport(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            guard url.pathExtension.lowercased() == "arrs" else {
                importError = String(localized: "Invalid Anywhere Routing Rule Set File.")
                return
            }
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let parsed = try RoutingRuleSetLoader.parse(Data(contentsOf: url))
            addRuleSet(parsed, from: url, fallbackName: "Imported")
        } catch {
            importError = error.localizedDescription
        }
    }

    private func subscribe(to rawValue: String) {
        guard let url = CustomRoutingRuleSet.validSubscriptionURL(from: rawValue) else {
            subscribeError = String(localized: "Invalid Anywhere Routing Rule Set URL.")
            return
        }
        Task {
            do {
                let parsed = try await RoutingRuleSetLoader.fetch(url)
                addRuleSet(parsed, from: url, fallbackName: "Subscription", subscriptionURL: url)
            } catch {
                subscribeError = error.localizedDescription
            }
        }
    }

    private func addRuleSet(_ parsed: RoutingRuleSetParser.ParseResult, from url: URL, fallbackName: String, subscriptionURL: URL? = nil) {
        let fileName = url.deletingPathExtension().lastPathComponent
        let name = parsed.name.isEmpty ? (fileName.isEmpty ? fallbackName : fileName) : parsed.name
        addRuleSet(
            CustomRoutingRuleSet(name: name, rules: parsed.rules, subscriptionURL: subscriptionURL, iconLight: parsed.iconLight, iconDark: parsed.iconDark),
            assignment: parsed.routing.assignmentId
        )
    }

    // MARK: - Persistence

    private func loadInitial() {
        draft = RoutingDraft(store: routingRuleSetStore)
        initialDraft = draft
    }

    private func save() {
        guard draft != initialDraft else { return }
        draft.store(changesFrom: initialDraft, in: routingRuleSetStore, using: operations.routingRuleSets)
    }
}
