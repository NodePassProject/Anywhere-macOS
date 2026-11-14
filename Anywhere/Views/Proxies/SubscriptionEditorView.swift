//
//  SubscriptionEditorView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct SubscriptionEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(ConfigurationStore.self) private var configurationStore

    let subscription: Subscription
    let onSave: (String, [UUID]) -> Void

    @State private var name = ""
    @State private var configurationIds: [UUID] = []

    private var configurations: [ProxyConfiguration] {
        configurationIds.compactMap { id in
            configurationStore.configurations.first { $0.id == id }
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

            if !configurationIds.isEmpty {
                Section("Proxies") {
                    ReorderableList(configurations) { source, destination in
                        configurationIds.move(fromOffsets: source, toOffset: destination)
                    } row: { _, configuration in
                        Text(configuration.name)
                            .lineLimit(1)
                    }
                }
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

    private func loadInitial() {
        name = subscription.name
        configurationIds = configurationStore.configurations(for: subscription).map(\.id)
    }

    private func save() {
        onSave(name.trimmingCharacters(in: .whitespaces), configurationIds)
        dismiss()
    }
}
