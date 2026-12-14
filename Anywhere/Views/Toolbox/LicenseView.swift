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
    @State private var isRecovering = false
    @State private var email = ""
    @State private var isSending = false
    @State private var recoveryNotice: String?
    @State private var recoveryError: String?
    @FocusState private var isEmailFocused: Bool

    private var activeLease: Lease? {
        isReplacing ? nil : license.lease
    }

    var body: some View {
        Form {
            if let lease = activeLease {
                licenseSections(lease)
            } else if isRecovering {
                recoverySection
            } else {
                activationSections
            }
        }
        .formStyle(.grouped)
        .toolbar {
            if activeLease == nil, isRecovering {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Back") {
                        isRecovering = false
                    }
                    .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        recover()
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(isSending || !LicenseEmail.isValid(email))
                }
            } else if activeLease == nil {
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
        .alert("Check Your Email", isPresented: Binding(
            get: { recoveryNotice != nil },
            set: { if !$0 { recoveryNotice = nil } }
        )) {
            Button("OK") {
                recoveryNotice = nil
                isRecovering = false
            }
        } message: {
            Text(recoveryNotice ?? "")
        }
        .alert("Recovery Failed", isPresented: Binding(
            get: { recoveryError != nil },
            set: { if !$0 { recoveryError = nil } }
        )) {
            Button("OK") { recoveryError = nil }
        } message: {
            Text(recoveryError ?? "")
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

    @ViewBuilder
    private var activationSections: some View {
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
        Section {
            Button("Lost Your Key?", systemImage: "envelope") {
                isRecovering = true
            }
            .disabled(isActivating)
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

    // MARK: - Recovery

    private var recoverySection: some View {
        Section {
            HStack {
                TextField(text: $email, prompt: Text(verbatim: "name@example.com")) {
                    TextWithColorfulIcon(title: "Email", systemName: "envelope.fill", foregroundStyle: .white, backgroundStyle: Color.blue.gradient)
                }
                .textContentType(.emailAddress)
                .autocorrectionDisabled()
                .focused($isEmailFocused)
                .disabled(isSending)
                if isSending {
                    ProgressView()
                        .controlSize(.small)
                }
            }
            .onAppear {
                isEmailFocused = true
            }
        } footer: {
            Text("Enter the email address used to purchase Anywhere. If a license is registered to it, its key will be sent there.")
        }
    }

    private func recover() {
        guard !isSending else { return }
        let address = LicenseEmail.normalized(email)
        isSending = true
        Task {
            do {
                try await license.recover(email: address)
                recoveryNotice = String(localized: "If a license is registered to \(address), its key has been sent there. If it does not arrive, check your spam folder and try again in 15 minutes.")
            } catch {
                recoveryError = error.localizedDescription
            }
            isSending = false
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
