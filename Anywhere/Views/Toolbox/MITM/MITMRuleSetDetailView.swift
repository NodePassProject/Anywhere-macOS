//
//  MITMRuleSetDetailView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private struct MITMDomainSuffixDraft: Identifiable, Equatable {
    let id = UUID()
    var value: String
}

struct MITMRuleSetDetailView: View {
    @Binding private var name: String
    @Binding private var isEnabled: Bool
    @Binding private var domainSuffixes: [String]
    @Binding private var rules: [MITMRule]
    private let isNameDisabled: Bool
    private let isReadOnly: Bool
    private let showsMITMDisabledNote: Bool
    private let parameters: [MITMParameter]
    private let parameterValue: (MITMParameter) -> Binding<String>
    private let subscriptionURL: URL?
    private let update: (() async throws -> Void)?

    @State private var suffixDrafts: [MITMDomainSuffixDraft]

    @State private var isUpdating = false
    @State private var updateSucceeded = false
    @State private var updateError: String?

    init(
        name: Binding<String>,
        isEnabled: Binding<Bool>,
        domainSuffixes: Binding<[String]>,
        rules: Binding<[MITMRule]>,
        isNameDisabled: Bool = false,
        isReadOnly: Bool = false,
        showsMITMDisabledNote: Bool = false,
        parameters: [MITMParameter] = [],
        parameterValue: @escaping (MITMParameter) -> Binding<String> = { _ in .constant("") },
        subscriptionURL: URL? = nil,
        update: (() async throws -> Void)? = nil
    ) {
        _name = name
        _isEnabled = isEnabled
        _domainSuffixes = domainSuffixes
        _rules = rules
        self.isNameDisabled = isNameDisabled
        self.isReadOnly = isReadOnly
        self.showsMITMDisabledNote = showsMITMDisabledNote
        self.parameters = parameters
        self.parameterValue = parameterValue
        self.subscriptionURL = subscriptionURL
        self.update = update
        _suffixDrafts = State(initialValue: domainSuffixes.wrappedValue.map { MITMDomainSuffixDraft(value: $0) })
    }

    var body: some View {
        Section {
            TextField("Name", text: $name)
                .disabled(isNameDisabled)
            Toggle("Enable", isOn: $isEnabled)
        } footer: {
            if showsMITMDisabledNote {
                Text("MITM rule sets won't take effect until MITM is enabled.")
            }
        }
        if let subscriptionURL {
            Section("Subscription") {
                Text(subscriptionURL.absoluteString)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .textSelection(.enabled)
                HStack {
                    Button {
                        refresh()
                    } label: {
                        Label("Update", systemImage: updateSucceeded ? "checkmark" : "arrow.clockwise")
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .disabled(isUpdating || update == nil)
                    Spacer()
                    if isUpdating {
                        ProgressView()
                            .controlSize(.small)
                    }
                }
                .alert("Update Failed", isPresented: Binding(
                    get: { updateError != nil },
                    set: { if !$0 { updateError = nil } }
                )) {
                    Button("OK") { updateError = nil }
                } message: {
                    Text(updateError ?? "")
                }
            }
        }
        ForEach(parameters) { parameter in
            Section {
                parameterRow(parameter)
            } footer: {
                if let description = parameter.description, !description.isEmpty {
                    Text(description)
                }
            }
        }
        if isReadOnly {
            if !domainSuffixes.isEmpty {
                Section("Domain Suffixes") {
                    ForEach(domainSuffixes, id: \.self) { suffix in
                        Text(suffix)
                            .textSelection(.enabled)
                    }
                }
            }
        } else {
            Section("Domain Suffixes") {
                DraftTable($suffixDrafts, value: \.value, prompt: "anywhere.com", emptyText: "No domain suffixes") {
                    MITMDomainSuffixDraft(value: "")
                }
                .onChange(of: suffixDrafts) {
                    storeDomainSuffixes()
                }
            }
        }
        Section("Rules") {
            MITMRuleTable(rules: $rules, isReadOnly: isReadOnly)
        }
    }

    @ViewBuilder
    private func parameterRow(_ parameter: MITMParameter) -> some View {
        let label = parameter.label ?? parameter.name
        switch parameter.type {
        case .input:
            TextField(label, text: parameterValue(parameter), prompt: Text(parameter.defaultValue))
                .autocorrectionDisabled()
        case .picker:
            Picker(label, selection: parameterValue(parameter)) {
                ForEach(parameter.options, id: \.self) { option in
                    Text(option).tag(option)
                }
            }
        }
    }

    private func storeDomainSuffixes() {
        let suffixes = suffixDrafts
            .map { $0.value.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if suffixes != domainSuffixes {
            domainSuffixes = suffixes
        }
    }

    private func refresh() {
        guard let update else { return }
        isUpdating = true
        Task {
            do {
                try await update()
                isUpdating = false
                updateSucceeded = true
                try? await Task.sleep(for: .seconds(2))
                updateSucceeded = false
            } catch {
                isUpdating = false
                updateError = error.localizedDescription
            }
        }
    }
}

// MARK: - Rules

private struct MITMRuleTable: View {
    @Binding var rules: [MITMRule]
    let isReadOnly: Bool

    @State private var selection: MITMRule.ID?
    @State private var editor: Editor?

    private struct Editor: Identifiable {
        let id = UUID()
        var rule: MITMRule?
    }

    var body: some View {
        Table(rules, selection: $selection) {
            TableColumn("Operation") { rule in
                Text(rule.summaryTitle)
                    .lineLimit(1)
            }
            .width(170)
            TableColumn("Value") { rule in
                Text(rule.summarySubtitle)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
        .tableColumnHeaders(.hidden)
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .contextMenu(forSelectionType: MITMRule.ID.self) { ids in
            if !isReadOnly, let rule = rules.first(where: { ids.contains($0.id) }) {
                if Self.isEditable(rule) {
                    Button("Edit Rule") {
                        editor = Editor(rule: rule)
                    }
                }
                Button("Delete", role: .destructive) {
                    rules.removeAll { $0.id == rule.id }
                }
            }
        } primaryAction: { ids in
            guard !isReadOnly, let rule = rules.first(where: { ids.contains($0.id) }), Self.isEditable(rule) else { return }
            editor = Editor(rule: rule)
        }
        .overlay {
            if rules.isEmpty {
                Text("No rules")
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 72)
        .padding(.bottom, isReadOnly ? 0 : AddRemoveBar.height)
        .overlay(alignment: .bottom) {
            if !isReadOnly {
                AddRemoveBar(
                    isRemoveDisabled: selection == nil,
                    add: { editor = Editor(rule: nil) },
                    remove: removeSelectedRule
                )
            }
        }
        .sheet(item: $editor) { editor in
            MITMRuleEditorView(rule: editor.rule) { rule in
                if let index = rules.firstIndex(where: { $0.id == rule.id }) {
                    rules[index] = rule
                } else {
                    rules.append(rule)
                }
                selection = rule.id
            }
        }
    }

    private static func isEditable(_ rule: MITMRule) -> Bool {
        switch rule.operation {
        case .script, .streamScript, .bodyJSON: false
        default: true
        }
    }

    private func removeSelectedRule() {
        guard let index = rules.firstIndex(where: { $0.id == selection }) else { return }
        rules.remove(at: index)
        selection = (rules.indices.contains(index) ? rules[index] : rules.last)?.id
    }
}
