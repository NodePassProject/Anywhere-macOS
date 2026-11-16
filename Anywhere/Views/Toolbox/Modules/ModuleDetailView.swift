//
//  ModuleDetailView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct ModuleDetailView: View {
    @Binding var draft: ModuleDraft
    var showsMITMDisabledNote = false
    var assignment: (UUID) -> Binding<String?>
    var edit: (ModuleRuleSetReference) -> Void
    var remove: (ModuleRuleSetReference) -> Void
    var update: (() async throws -> Void)?

    @State private var isUpdating = false
    @State private var updateSucceeded = false
    @State private var updateError: String?

    var body: some View {
        Section {
            HStack(spacing: 12) {
                ModuleIconView(iconLight: draft.module.iconLight, iconDark: draft.module.iconDark, size: 48, cornerRadius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(draft.name(fallback: String(localized: "Module")))
                        .font(.headline)
                    if let description = draft.module.description, !description.isEmpty {
                        Text(description)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding(.vertical, 2)
            TextField("Name", text: $draft.module.name)
            Toggle("Enable", isOn: $draft.module.enabled)
        }
        if let url = draft.module.subscriptionURL {
            Section("Subscription") {
                Text(url.absoluteString)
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
        ForEach(draft.module.mitmParameters) { parameter in
            Section {
                parameterRow(parameter)
            } footer: {
                if let description = parameter.description, !description.isEmpty {
                    Text(description)
                }
            }
        }
        if !draft.routingRuleSets.isEmpty {
            Section("Routing Rule Sets") {
                ForEach(draft.routingRuleSets) { ruleSet in
                    ruleSetRow(.routing(ruleSet.id), name: ruleSet.name, systemImage: "arrow.triangle.branch") {
                        AssignmentMenuButton(selection: assignment(ruleSet.id))
                    }
                }
            }
        }
        if !draft.module.mitmRuleSets.isEmpty {
            Section {
                ForEach($draft.module.mitmRuleSets) { $ruleSet in
                    ruleSetRow(.mitm(ruleSet.id), name: ruleSet.name, systemImage: "key.horizontal") {
                        Toggle("Enable", isOn: $ruleSet.enabled)
                            .labelsHidden()
                    }
                }
            } header: {
                Text("MITM Rule Sets")
            } footer: {
                if showsMITMDisabledNote {
                    Text("MITM rule sets won't take effect until MITM is enabled.")
                }
            }
        }
        if draft.ruleSetCount == 0 {
            Section {
                Text("No Rule Sets")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    // MARK: - Rule Sets

    private func ruleSetRow(
        _ ruleSet: ModuleRuleSetReference,
        name: String,
        systemImage: String,
        @ViewBuilder accessory: () -> some View
    ) -> some View {
        LabeledContent {
            accessory()
            Button("Details", systemImage: "info.circle") {
                edit(ruleSet)
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: systemImage)
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
                Text(Self.displayName(name))
                    .lineLimit(1)
            }
        }
        .contextMenu {
            Button("Details") {
                edit(ruleSet)
            }
            if !draft.isSubscribed {
                Button("Delete", role: .destructive) {
                    remove(ruleSet)
                }
            }
        }
    }

    private static func displayName(_ name: String) -> String {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? String(localized: "Rule Set") : name
    }

    // MARK: - Parameters

    @ViewBuilder
    private func parameterRow(_ parameter: MITMParameter) -> some View {
        let label = parameter.label ?? parameter.name
        switch parameter.type {
        case .input:
            TextField(label, text: parameterBinding(parameter), prompt: Text(parameter.defaultValue))
                .autocorrectionDisabled()
        case .picker:
            Picker(label, selection: parameterBinding(parameter)) {
                ForEach(parameter.options, id: \.self) { option in
                    Text(option).tag(option)
                }
            }
        }
    }

    private func parameterBinding(_ parameter: MITMParameter) -> Binding<String> {
        Binding {
            draft.module.mitmParameterValue(name: parameter.name) ?? parameter.defaultValue
        } set: { newValue in
            draft.setMITMParameterValue(name: parameter.name, value: newValue)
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
