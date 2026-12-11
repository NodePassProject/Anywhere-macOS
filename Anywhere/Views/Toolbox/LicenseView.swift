//
//  LicenseView.swift
//  Anywhere
//
//  Created by NodePassProject on 12/11/26.
//

import SwiftUI

struct LicenseView: View {
    let suggestedKey: String?

    @Environment(\.dismiss) private var dismiss
    @Environment(LicenseController.self) private var license

    @State private var key = ""
    @State private var isReplacing = false
    @State private var isActivating = false
    @State private var activationError: String?
    @State private var showRemoveConfirm = false

    private var activeLease: Lease? {
        isReplacing ? nil : license.lease
    }

    var body: some View {
        Form {
            if let lease = activeLease {
                licenseSections(lease)
            } else {
                activationSection
            }
        }
        .formStyle(.grouped)
        .toolbar {
            if activeLease == nil {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Activate") {
                        activate()
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(isActivating || !LicenseKey.isComplete(key))
                }
            } else {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .alert("Activation Failed", isPresented: Binding(
            get: { activationError != nil },
            set: { if !$0 { activationError = nil } }
        )) {
            Button("OK") { activationError = nil }
        } message: {
            Text(activationError ?? "")
        }
        .alert("Remove License", isPresented: $showRemoveConfirm) {
            Button("Remove", role: .destructive) {
                license.remove()
                key = ""
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Anywhere will not connect until a license is activated again.")
        }
        .onAppear {
            if let suggestedKey, LicenseKey.normalized(suggestedKey) != license.key {
                key = LicenseKey.formatted(suggestedKey)
                isReplacing = true
            } else if let stored = license.key {
                key = LicenseKey.formatted(stored)
            }
        }
    }

    // MARK: - Activation

    private var activationSection: some View {
        Section {
            HStack {
                TextField(text: $key, prompt: Text(verbatim: LicenseKey.placeholder)) {
                    TextWithColorfulIcon(title: "License Key", systemName: "key.fill", foregroundStyle: .white, backgroundStyle: Color.indigo.gradient)
                }
                .autocorrectionDisabled()
                .disabled(isActivating)
                if isActivating {
                    ProgressView()
                        .controlSize(.small)
                }
            }
        } footer: {
            Text(license.refusal?.message ?? String(localized: "Enter your license key to activate Anywhere on this Mac."))
        }
    }

    private func activate() {
        guard !isActivating else { return }
        isActivating = true
        Task {
            do {
                try await license.activate(key: key)
                isReplacing = false
            } catch {
                activationError = error.localizedDescription
            }
            isActivating = false
        }
    }

    // MARK: - License

    @ViewBuilder
    private func licenseSections(_ lease: Lease) -> some View {
        Section {
            LabeledContent {
                Text(license.key.map(LicenseKey.masked) ?? "—")
                    .monospaced()
            } label: {
                TextWithColorfulIcon(title: "License Key", systemName: "key.fill", foregroundStyle: .white, backgroundStyle: Color.indigo.gradient)
            }
            LabeledContent {
                Text(lease.licenseExpiresAt?.formatted(date: .abbreviated, time: .omitted) ?? String(localized: "Never"))
            } label: {
                TextWithColorfulIcon(title: "Expires", systemName: "calendar", foregroundStyle: .white, backgroundStyle: Color.red.gradient)
            }
        }
        Section {
            Button("Remove License", systemImage: "trash", role: .destructive) {
                showRemoveConfirm = true
            }
        }
    }
}
