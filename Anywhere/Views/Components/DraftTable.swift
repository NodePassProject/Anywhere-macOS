//
//  DraftTable.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI

struct DraftTable<Draft: Identifiable, Accessory: View>: View {
    @Binding private var drafts: [Draft]
    private let value: WritableKeyPath<Draft, String>
    private let prompt: LocalizedStringKey
    private let emptyText: LocalizedStringKey
    private let makeDraft: () -> Draft
    private let accessory: (Binding<Draft>) -> Accessory

    @State private var selection: Draft.ID?
    @FocusState private var focusedDraft: Draft.ID?

    init(
        _ drafts: Binding<[Draft]>,
        value: WritableKeyPath<Draft, String>,
        prompt: LocalizedStringKey,
        emptyText: LocalizedStringKey,
        makeDraft: @escaping () -> Draft,
        @ViewBuilder accessory: @escaping (Binding<Draft>) -> Accessory
    ) {
        _drafts = drafts
        self.value = value
        self.prompt = prompt
        self.emptyText = emptyText
        self.makeDraft = makeDraft
        self.accessory = accessory
    }

    var body: some View {
        Table(drafts, selection: $selection) {
            TableColumn(prompt) { draft in
                HStack {
                    TextField(prompt, text: text(for: draft.id), prompt: Text(prompt))
                        .labelsHidden()
                        .autocorrectionDisabled()
                        .lineLimit(1)
                        .focused($focusedDraft, equals: draft.id)
                    accessory(binding(for: draft))
                }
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

    private func binding(for draft: Draft) -> Binding<Draft> {
        Binding {
            drafts.first { $0.id == draft.id } ?? draft
        } set: { newValue in
            guard let index = drafts.firstIndex(where: { $0.id == draft.id }) else { return }
            drafts[index] = newValue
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

extension DraftTable where Accessory == EmptyView {
    init(
        _ drafts: Binding<[Draft]>,
        value: WritableKeyPath<Draft, String>,
        prompt: LocalizedStringKey,
        emptyText: LocalizedStringKey,
        makeDraft: @escaping () -> Draft
    ) {
        self.init(drafts, value: value, prompt: prompt, emptyText: emptyText, makeDraft: makeDraft) { _ in
            EmptyView()
        }
    }
}
