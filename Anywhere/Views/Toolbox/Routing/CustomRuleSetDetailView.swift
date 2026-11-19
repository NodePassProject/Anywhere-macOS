//
//  CustomRuleSetDetailView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct CustomRuleSetDetailView: View {
    @Binding var name: String
    @Binding var rules: [RoutingRuleDraft]
    @Binding var assignment: String?
    var isNameDisabled = false
    var isReadOnly = false
    var isAssignmentDisabled = false
    var subscriptionURL: URL?
    var update: (() async throws -> Void)?

    @State private var isUpdating = false
    @State private var updateSucceeded = false
    @State private var updateError: String?

    var body: some View {
        Section {
            TextField("Name", text: $name)
                .disabled(isNameDisabled)
            LabeledContent("Route To") {
                AssignmentMenuButton(selection: $assignment)
            }
            .disabled(isAssignmentDisabled)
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
        Section("Rules") {
            RoutingRuleTable(rules: $rules, isReadOnly: isReadOnly)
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

private struct RoutingRuleTable: View {
    private static let types: [RoutingRuleType] = [.domainSuffix, .domainKeyword, .ipCIDR, .ipCIDR6, .processName]

    @Binding var rules: [RoutingRuleDraft]
    let isReadOnly: Bool

    @State private var selection: RoutingRuleDraft.ID?
    @FocusState private var focusedRule: RoutingRuleDraft.ID?

    var body: some View {
        Table(rules, selection: $selection) {
            TableColumn("Type") { rule in
                if isReadOnly {
                    Text(rule.type.displayLabel)
                        .foregroundStyle(.secondary)
                } else {
                    Picker("Type", selection: type(for: rule.id)) {
                        ForEach(Self.types, id: \.self) { type in
                            Text(type.displayLabel).tag(type)
                        }
                    }
                    .labelsHidden()
                    .controlSize(.small)
                }
            }
            .width(140)
            TableColumn("Value") { rule in
                if isReadOnly {
                    Text(rule.value)
                        .lineLimit(1)
                } else {
                    TextField("Value", text: value(for: rule.id), prompt: Text(Self.placeholder(for: rule.type)))
                        .labelsHidden()
                        .autocorrectionDisabled()
                        .lineLimit(1)
                        .focused($focusedRule, equals: rule.id)
                        .id(rule.id)
                }
            }
        }
        .font(.system(size: 12, design: .monospaced))
        .tableColumnHeaders(.hidden)
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .onChange(of: selection) { _, selection in
            if let selection, !isReadOnly { focusedRule = selection }
        }
        .onChange(of: focusedRule) { _, focusedRule in
            selection = focusedRule
        }
        .overlay {
            if rules.isEmpty {
                Text("No rules")
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 72)
        .padding(.bottom, isReadOnly ? 0 : AddRemoveBar.height)
        .overlay(alignment: .bottom) {
            if !isReadOnly {
                AddRemoveBar(
                    isAddDisabled: focusedRule != nil,
                    isRemoveDisabled: selection == nil,
                    add: addRule,
                    remove: removeSelectedRule
                )
            }
        }
    }

    private static func placeholder(for type: RoutingRuleType) -> String {
        switch type {
        case .domainSuffix: "example.com"
        case .domainKeyword: "example"
        case .ipCIDR: "10.0.0.0/8"
        case .ipCIDR6: "2001:db8::/32"
        case .processName: "Safari"
        }
    }

    private func type(for id: RoutingRuleDraft.ID) -> Binding<RoutingRuleType> {
        Binding {
            rules.first { $0.id == id }?.type ?? .domainSuffix
        } set: { newValue in
            guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
            rules[index].type = newValue
        }
    }

    private func value(for id: RoutingRuleDraft.ID) -> Binding<String> {
        Binding {
            rules.first { $0.id == id }?.value ?? ""
        } set: { newValue in
            guard let index = rules.firstIndex(where: { $0.id == id }) else { return }
            rules[index].value = newValue
        }
    }

    private func addRule() {
        let rule = RoutingRuleDraft(type: .domainSuffix, value: "")
        rules.append(rule)
        focusedRule = rule.id
    }

    private func removeSelectedRule() {
        guard let index = rules.firstIndex(where: { $0.id == selection }) else { return }
        rules.remove(at: index)
        selection = (rules.indices.contains(index) ? rules[index] : rules.last)?.id
    }
}
