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
    static let readableContentTypes: [UTType] = [.pkcs12]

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
    private static let defaultName = "Anywhere Root Certificate"

    @Environment(\.controlActiveState) private var controlActiveState
    @Environment(MITMCertificateController.self) private var controller

    @State private var exportedDocument: CertificateDocument?
    @State private var isExporting = false
    @State private var exportPassword = ""
    @State private var showExportPassword = false
    @State private var isImporting = false
    @State private var pendingImport: Data?
    @State private var importPassword = ""
    @State private var showImportPassword = false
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
                contentType: .pkcs12,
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
            .alert("Import Certificate", isPresented: $showImportPassword) {
                SecureField("Password", text: $importPassword)
                Button("Import") {
                    importCertificate()
                }
                Button("Cancel", role: .cancel) {
                    clearPendingImport()
                }
            } message: {
                Text("Enter the password for the certificate file.")
            }
            .alert("Export Certificate", isPresented: $showExportPassword) {
                SecureField("Password", text: $exportPassword)
                Button("Export") {
                    exportCertificate()
                }
                .disabled(exportPassword.isEmpty)
                Button("Cancel", role: .cancel) {
                    exportPassword = ""
                }
            } message: {
                Text("Set a password to protect the exported certificate and its private key.")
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
                Button("Install Certificate", systemImage: "square.and.arrow.down") {
                    installCertificate()
                }
                Button("Export Certificate", systemImage: "square.and.arrow.up") {
                    exportPassword = ""
                    showExportPassword = true
                }
            }
            Section {
                Button("Regenerate Certificate", systemImage: "arrow.clockwise") {
                    showRegenerateConfirm = true
                }
                Button("Delete Certificate", systemImage: "trash", role: .destructive) {
                    showDeleteConfirm = true
                }
            }
        } else {
            Section {
                Button("Generate Certificate", systemImage: "plus") {
                    perform { try controller.ensureCA() }
                }
                Button("Import Certificate", systemImage: "square.and.arrow.down") {
                    isImporting = true
                }
                .fileImporter(isPresented: $isImporting, allowedContentTypes: [.pkcs12]) { result in
                    handleImportedFile(result)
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
            return String(localized: "Generate or import a certificate to begin.")
        }
        return controller.isTrusted
            ? String(localized: "\(controller.name ?? Self.defaultName) is installed and trusted.")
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

    private func handleImportedFile(_ result: Result<URL, Error>) {
        do {
            let url = try result.get()
            let accessing = url.startAccessingSecurityScopedResource()
            defer { if accessing { url.stopAccessingSecurityScopedResource() } }
            pendingImport = try Data(contentsOf: url)
            importPassword = ""
            showImportPassword = true
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func importCertificate() {
        defer { clearPendingImport() }
        guard let data = pendingImport else { return }
        do {
            try controller.importCertificate(data, password: importPassword)
        } catch AnywhereError.certificate(.incorrectPassword) {
            errorMessage = String(localized: "Incorrect password.")
        } catch AnywhereError.certificate(.importFailed) {
            errorMessage = String(localized: "Invalid certificate file.")
        } catch AnywhereError.certificate(.unusableAuthority(let detail)) {
            errorMessage = String(localized: "This certificate cannot be used as a root certificate.") + "\n" + detail
        } catch {
            errorMessage = String(describing: error)
        }
    }

    private func clearPendingImport() {
        pendingImport = nil
        importPassword = ""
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
        defer { exportPassword = "" }
        do {
            exportedDocument = CertificateDocument(data: try controller.exportCertificate(password: exportPassword))
            isExporting = true
        } catch {
            errorMessage = String(localized: "Failed to export certificate.") + "\n" + String(describing: error)
        }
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
