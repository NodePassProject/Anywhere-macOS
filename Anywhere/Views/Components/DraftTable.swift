//
//  DraftTable.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI

struct DraftTable<Draft: Identifiable>: View {
    @Binding private var drafts: [Draft]
    private let value: WritableKeyPath<Draft, String>
    private let prompt: LocalizedStringKey
    private let emptyText: LocalizedStringKey
    private let makeDraft: () -> Draft

    @State private var selection: Draft.ID?
    @FocusState private var focusedDraft: Draft.ID?

    init(
        _ drafts: Binding<[Draft]>,
        value: WritableKeyPath<Draft, String>,
        prompt: LocalizedStringKey,
        emptyText: LocalizedStringKey,
        makeDraft: @escaping () -> Draft
    ) {
        _drafts = drafts
        self.value = value
        self.prompt = prompt
        self.emptyText = emptyText
        self.makeDraft = makeDraft
    }

    var body: some View {
        Table(drafts, selection: $selection) {
            TableColumn(prompt) { draft in
                TextField(prompt, text: text(for: draft.id), prompt: Text(prompt))
                    .labelsHidden()
                    .autocorrectionDisabled()
                    .lineLimit(1)
                    .focused($focusedDraft, equals: draft.id)
                    .id(draft.id)
            }
        }
        .tableColumnHeaders(.hidden)
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .onChange(of: selection) { _, selection in
            if let selection { focusedDraft = selection }
        }
        .onChange(of: focusedDraft) { _, focusedDraft in
            selection = focusedDraft
        }
        .overlay {
            if drafts.isEmpty {
                Text(emptyText)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(minHeight: 72)
        .padding(.bottom, AddRemoveBar.height)
        .overlay(alignment: .bottom) {
            AddRemoveBar(
                isAddDisabled: focusedDraft != nil,
                isRemoveDisabled: selection == nil,
                add: addDraft,
                remove: removeSelectedDraft
            )
        }
    }

    private func text(for id: Draft.ID) -> Binding<String> {
        Binding {
            drafts.first { $0.id == id }?[keyPath: value] ?? ""
        } set: { newValue in
            guard let index = drafts.firstIndex(where: { $0.id == id }) else { return }
            drafts[index][keyPath: value] = newValue
        }
    }

    private func addDraft() {
        let draft = makeDraft()
        drafts.append(draft)
        focusedDraft = draft.id
    }

    private func removeSelectedDraft() {
        guard let index = drafts.firstIndex(where: { $0.id == selection }) else { return }
        drafts.remove(at: index)
        selection = (drafts.indices.contains(index) ? drafts[index] : drafts.last)?.id
    }
}
