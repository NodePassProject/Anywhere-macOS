//
//  CertificatesView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/12/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private struct FingerprintDraft: Identifiable, Equatable {
    let id = UUID()
    var value: String
}

struct CertificatesView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(Operations.self) private var operations
    @Environment(CertificateStore.self) private var certificateStore

    @State private var fingerprintDrafts: [FingerprintDraft] = []

    @State private var allowInsecure = AWCore.getAllowInsecure()
    @State private var showingInsecureAlert = false

    var body: some View {
        Form {
            Section {
                Toggle(isOn: Binding(
                    get: { allowInsecure },
                    set: { newValue in
                        if newValue {
                            showingInsecureAlert = true
                        } else {
                            allowInsecure = false
                        }
                    }
                ), label: {
                    TextWithColorfulIcon(title: "Allow Insecure", systemName: "exclamationmark.shield.fill", foregroundStyle: .white, backgroundStyle: Color.red.gradient)
                })
                .tint(.red)
            }
            Section {
                DraftTable($fingerprintDrafts, value: \.value, prompt: "SHA-256 Fingerprint", emptyText: "No trusted certificates") {
                    FingerprintDraft(value: "")
                }
                .font(.system(size: 12, design: .monospaced))
            } header: {
                Text("Trusted Certificates")
            }
        }
        .formStyle(.grouped)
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
        .alert("Allow Insecure", isPresented: $showingInsecureAlert) {
            Button("Allow Anyway", role: .destructive) {
                allowInsecure = true
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This will skip TLS certificate validation, making your connections vulnerable to MITM attacks.")
        }
    }

    private func loadInitial() {
        fingerprintDrafts = certificateStore.fingerprints.map { FingerprintDraft(value: $0) }
    }

    private func save() {
        operations.certificates.replaceAll(with: fingerprintDrafts.map(\.value))
        if allowInsecure != AWCore.getAllowInsecure() {
            AWCore.setAllowInsecure(allowInsecure)
            AWNotificationCenter.post(.certificatePolicy)
        }
    }
}
