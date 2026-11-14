//
//  GroupEditorView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct GroupEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ConfigurationStore.self) private var configurationStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(GroupStore.self) private var groupStore

    let kind: ProxyGroup.Kind
    let group: ProxyGroup?
    let onSave: (ProxyGroup) -> Void

    @State private var name = ""
    @State private var memberIds: [UUID] = []
    @State private var selection: UUID?

    init(kind: ProxyGroup.Kind, group: ProxyGroup? = nil, onSave: @escaping (ProxyGroup) -> Void) {
        self.kind = kind
        self.group = group
        self.onSave = onSave
    }

    private var members: [PickerItem] {
        memberIds.compactMap(member(for:))
    }

    private var candidates: [PickerItem] {
        let taken = Set(
            groupStore.groups(of: kind)
                .filter { $0.id != group?.id }
                .flatMap(\.memberIds)
        ).union(memberIds)
        switch kind {
        case .servers:
            return configurationStore.configurations
                .filter { $0.subscriptionId == nil && !taken.contains($0.id) }
                .map { PickerItem(id: $0.id, name: $0.name) }
        case .chains:
            return chainStore.chains
                .filter { !taken.contains($0.id) }
                .map { PickerItem(id: $0.id, name: $0.name) }
        }
    }

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        Form {
            Section {
                TextField(text: $name, prompt: Text("Name")) {
                    TextWithColorfulIcon(title: "Name", systemName: "tag.fill", foregroundStyle: .white, backgroundStyle: Color.gray.gradient)
                }
                .autocorrectionDisabled()
            }

            Section(kind == .servers ? "Proxies" : "Chains") {
                memberList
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

    // MARK: - Members

    private var memberList: some View {
        let candidates = candidates
        return ReorderableList(
            members,
            selection: $selection,
            bar: AddRemoveBar(
                isAddDisabled: candidates.isEmpty,
                isRemoveDisabled: selection == nil,
                remove: removeSelectedMember
            ) {
                ForEach(candidates) { candidate in
                    Button(candidate.name) {
                        memberIds.append(candidate.id)
                    }
                }
            }
        ) { source, destination in
            memberIds.move(fromOffsets: source, toOffset: destination)
        } row: { _, member in
            Text(member.name)
                .lineLimit(1)
        }
    }

    private func member(for id: UUID) -> PickerItem? {
        switch kind {
        case .servers:
            configurationStore.configurations.first { $0.id == id }.map { PickerItem(id: id, name: $0.name) }
        case .chains:
            chainStore.chains.first { $0.id == id }.map { PickerItem(id: id, name: $0.name) }
        }
    }

    private func removeSelectedMember() {
        guard let index = memberIds.firstIndex(where: { $0 == selection }) else { return }
        memberIds.remove(at: index)
        selection = memberIds.indices.contains(index) ? memberIds[index] : memberIds.last
    }

    // MARK: - Group

    private func loadInitial() {
        guard let group else { return }
        name = group.name
        memberIds = group.memberIds.filter { member(for: $0) != nil }
    }

    private func save() {
        var result = group ?? ProxyGroup(name: name, kind: kind)
        result.name = name.trimmingCharacters(in: .whitespaces)
        result.memberIds = memberIds
        onSave(result)
        dismiss()
    }
}
