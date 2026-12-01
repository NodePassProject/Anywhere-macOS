//
//  MITMView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import UniformTypeIdentifiers
import AnywhereCore
import AnywhereData

private enum MITMPane: Hashable {
    case general
    case certificate
    case ruleSet(UUID)
}

struct MITMView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations
    @Environment(MITMRuleSetStore.self) private var mitmRuleSetStore
    @Environment(MITMCertificateController.self) private var certificateController

    @State private var selectedPane = MITMPane.general
    @State private var revision = 0

    @State private var draft = MITMDraft()
    @State private var initialDraft = MITMDraft()

    @State private var showFileImporter = false
    @State private var importError: String?

    @State private var showSubscribeAlert = false
    @State private var subscribeURL = ""
    @State private var subscribeError: String?

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(selection: $selectedPane) {
                TextWithColorfulIcon(title: "MITM", systemName: "key.horizontal.fill", foregroundStyle: .white, backgroundStyle: Color.teal.gradient)
                    .tag(MITMPane.general)
                HStack {
                    TextWithColorfulIcon(title: "Root Certificate", systemName: "lock.rectangle.fill", foregroundStyle: .white, backgroundStyle: Color.green.gradient)
                    Spacer()
                    Image(systemName: certificateController.statusSymbol)
                        .foregroundStyle(certificateController.statusColor)
                }
                .tag(MITMPane.certificate)
                if !draft.ruleSets.isEmpty {
                    Section("Rule Sets") {
                        ForEach(draft.ruleSets) { ruleSet in
                            HStack(spacing: 10) {
                                RuleSetIconView(iconLight: ruleSet.iconLight, iconDark: ruleSet.iconDark)
                                Text(ruleSet.name(fallback: String(localized: "Rule Set")))
                                    .lineLimit(1)
                            }
                            .tag(MITMPane.ruleSet(ruleSet.id))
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
                    let id = ruleSet.wrappedValue.id
                    MITMRuleSetDetailView(
                        name: ruleSet.name,
                        isEnabled: ruleSet.enabled,
                        domainSuffixes: ruleSet.domainSuffixes,
                        rules: ruleSet.rules,
                        isNameDisabled: isStored(id),
                        parameters: ruleSet.wrappedValue.parameters,
                        parameterValue: { parameter in parameterValue(parameter, in: ruleSet) },
                        subscriptionURL: ruleSet.wrappedValue.subscriptionURL,
                        update: isStored(id) ? { try await update(id) } : nil
                    )
                    .id([id.uuidString, String(revision)])
                } else if selectedPane == .certificate {
                    MITMCertificateView()
                } else {
                    Section {
                        Toggle(isOn: $draft.isEnabled) {
                            TextWithColorfulIcon(title: "MITM", systemName: "key.horizontal.fill", foregroundStyle: .white, backgroundStyle: Color.teal.gradient)
                        }
                        if draft.isEnabled {
                            Toggle("MITM for this Mac", isOn: $draft.isHostEnabled)
                            Toggle("MITM for Gateway", isOn: $draft.isGatewayEnabled)
                        }
                    }
                }
            }
            .formStyle(.grouped)
            .sheetSplitViewDetailWidth()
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
        .sheetSplitViewFrame()
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [UTType(filenameExtension: "amrs") ?? .data]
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
            TextField("Anywhere MITM Rule Set URL", text: $subscribeURL)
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
                    addRuleSet(MITMRuleSet(name: String(localized: "Rule Set")))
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

    private var selectedRuleSet: Binding<MITMRuleSet>? {
        guard case .ruleSet(let id) = selectedPane,
              let current = draft.ruleSets.first(where: { $0.id == id }) else { return nil }
        return Binding {
            draft.ruleSets.first { $0.id == id } ?? current
        } set: { newValue in
            guard let index = draft.ruleSets.firstIndex(where: { $0.id == id }) else { return }
            draft.ruleSets[index] = newValue
        }
    }

    private func parameterValue(_ parameter: MITMParameter, in ruleSet: Binding<MITMRuleSet>) -> Binding<String> {
        Binding {
            parameter.effectiveValue(ruleSet.wrappedValue.parameterValues[parameter.name])
        } set: { newValue in
            ruleSet.wrappedValue.setParameterValue(name: parameter.name, value: newValue)
        }
    }

    private func isStored(_ id: UUID) -> Bool {
        initialDraft.ruleSets.contains { $0.id == id }
    }

    // MARK: - Editing

    private func addRuleSet(_ ruleSet: MITMRuleSet) {
        draft.ruleSets.append(ruleSet)
        selectedPane = .ruleSet(ruleSet.id)
    }

    private func removeRuleSet(_ id: UUID) {
        draft.ruleSets.removeAll { $0.id == id }
        if selectedPane == .ruleSet(id) {
            selectedPane = .general
        }
    }

    private func update(_ id: UUID) async throws {
        let updated = try await operations.mitmRuleSets.refresh(id: id)
        initialDraft.replaceRuleSet(with: updated, keepingEdits: false)
        draft.replaceRuleSet(with: updated, keepingEdits: true)
        revision += 1
    }

    // MARK: - Import

    private func handleFileImport(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            guard url.pathExtension.lowercased() == "amrs" else {
                importError = String(localized: "Invalid Anywhere MITM Rule Set File.")
                return
            }
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            let data = try Data(contentsOf: url)
            guard let ruleSet = Self.ruleSet(from: data, url: url, fallbackName: "Imported", subscriptionURL: nil, error: &importError) else { return }
            addRuleSet(ruleSet)
        } catch {
            importError = error.localizedDescription
        }
    }

    private func subscribe(to rawValue: String) {
        guard let url = MITMRuleSet.validSubscriptionURL(from: rawValue) else {
            subscribeError = String(localized: "Invalid Anywhere MITM Rule Set URL.")
            return
        }
        Task {
            do {
                let (data, response) = try await URLSession.shared.data(from: url)
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    subscribeError = "HTTP \(http.statusCode)"
                    return
                }
                guard let ruleSet = Self.ruleSet(from: data, url: url, fallbackName: "Subscription", subscriptionURL: url, error: &subscribeError) else { return }
                addRuleSet(ruleSet)
            } catch {
                subscribeError = error.localizedDescription
            }
        }
    }

    private static func ruleSet(from data: Data, url: URL, fallbackName: String, subscriptionURL: URL?, error: inout String?) -> MITMRuleSet? {
        guard let body = String(data: data, encoding: .utf8) else {
            error = String(localized: "Unknown content.")
            return nil
        }
        let parsed = MITMRuleSetParser.parse(body)
        guard parsed.rules.count <= MITMRuleSet.maxRuleCount else {
            error = String(localized: "Rule set is too large.")
            return nil
        }
        let fileName = url.deletingPathExtension().lastPathComponent
        return MITMRuleSet(
            name: parsed.name.isEmpty ? (fileName.isEmpty ? fallbackName : fileName) : parsed.name,
            domainSuffixes: parsed.domainSuffixes,
            rules: parsed.rules,
            parameters: parsed.parameters,
            subscriptionURL: subscriptionURL,
            iconLight: parsed.iconLight,
            iconDark: parsed.iconDark
        )
    }

    // MARK: - Persistence

    private func loadInitial() {
        draft = MITMDraft(store: mitmRuleSetStore)
        initialDraft = draft
    }

    private func save() {
        guard draft != initialDraft else { return }
        draft.store(changesFrom: initialDraft, in: mitmRuleSetStore, using: operations.mitmRuleSets)
    }
}
