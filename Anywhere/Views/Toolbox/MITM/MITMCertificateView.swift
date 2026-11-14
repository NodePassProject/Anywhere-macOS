//
//  MITMCertificateView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import UniformTypeIdentifiers
import AnywhereCore
import AnywhereData

nonisolated private struct CertificateDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.x509Certificate]

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}

struct MITMCertificateView: View {
    private static let fileName = "AnywhereRootCertificate"

    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(MITMCertificateController.self) private var controller

    @State private var exportedDocument: CertificateDocument?
    @State private var isExporting = false
    @State private var showRegenerateConfirm = false
    @State private var showDeleteConfirm = false
    @State private var errorMessage: String?

    var body: some View {
        Section {
            HStack(spacing: 12) {
                Image("certificate")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 48)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Image(systemName: controller.statusSymbol)
                            .foregroundStyle(controller.statusColor)
                        Text(statusTitle)
                            .font(.headline)
                    }
                    Text(statusSubtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
            .animation(.default, value: controller.hasCA)
            .animation(.default, value: controller.isTrusted)
            .onAppear { controller.refresh() }
            .onChange(of: controlActiveState) { _, state in
                if state == .key { controller.refresh() }
            }
            .fileExporter(
                isPresented: $isExporting,
                document: exportedDocument,
                contentType: .x509Certificate,
                defaultFilename: Self.fileName
            ) { result in
                if case .failure(let error) = result {
                    errorMessage = error.localizedDescription
                }
            }
            .alert("Regenerate Certificate", isPresented: $showRegenerateConfirm) {
                Button("Regenerate", role: .destructive) {
                    perform { try controller.regenerate() }
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Any previously installed certificate will stop working until you install the new one.")
            }
            .alert("Delete Certificate", isPresented: $showDeleteConfirm) {
                Button("Delete", role: .destructive) {
                    controller.delete()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("You'll need to regenerate a certificate to use MITM again.")
            }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
        if controller.hasCA {
            Section {
                Button("Install Certificate") {
                    installCertificate()
                }
                Button("Export Certificate") {
                    exportCertificate()
                }
            }
            Section {
                Button("Regenerate Certificate") {
                    showRegenerateConfirm = true
                }
                Button("Delete Certificate", role: .destructive) {
                    showDeleteConfirm = true
                }
            }
        } else {
            Section {
                Button("Generate Certificate", systemImage: "plus") {
                    perform { try controller.ensureCA() }
                }
            }
        }
    }

    // MARK: - Status

    private var statusTitle: String {
        if !controller.hasCA { return String(localized: "No Certificate") }
        return controller.isTrusted ? String(localized: "Trusted") : String(localized: "Not Trusted")
    }

    private var statusSubtitle: String {
        if !controller.hasCA {
            return String(localized: "Generate a certificate to begin.")
        }
        return controller.isTrusted
            ? String(localized: "Anywhere Root Certificate is installed and trusted.")
            : String(localized: "Install the certificate and set it to Always Trust in Keychain Access to use MITM.")
    }

    // MARK: - Actions

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
        } catch {
            errorMessage = String(describing: error)
        }
    }

    private func installCertificate() {
        guard let data = controller.certificateData() else {
            errorMessage = String(localized: "Failed to export certificate.")
            return
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(Self.fileName).cer")
        perform {
            try data.write(to: url, options: .atomic)
            NSWorkspace.shared.open(url)
        }
    }

    private func exportCertificate() {
        guard let data = controller.certificateData() else {
            errorMessage = String(localized: "Failed to export certificate.")
            return
        }
        exportedDocument = CertificateDocument(data: data)
        isExporting = true
    }
}

extension MITMCertificateController {
    var statusSymbol: String {
        if !hasCA { return "xmark.circle.fill" }
        return isTrusted ? "checkmark.circle.fill" : "exclamationmark.circle.fill"
    }

    var statusColor: Color {
        if !hasCA { return .red }
        return isTrusted ? .green : .orange
    }
}
