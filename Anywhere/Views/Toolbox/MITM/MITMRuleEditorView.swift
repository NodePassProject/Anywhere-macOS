//
//  MITMRuleEditorView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct MITMRuleEditorView: View {
    @Environment(\.dismiss) private var dismiss

    let rule: MITMRule?
    let onCommit: (MITMRule) -> Void

    @State private var phase: MITMPhase = .httpRequest
    @State private var operationKind: OperationKind = .headerAdd

    @State private var headerName = ""
    @State private var headerValue = ""
    @State private var urlPattern = ""
    @State private var replacement = ""
    @State private var searchText = ""
    @State private var rewriteMode: RewriteMode = .transparent
    @State private var rewriteURL = ""
    @State private var rejectText = ""
    @State private var rejectData = ""

    private enum OperationKind: String, CaseIterable, Identifiable {
        case rewrite
        case headerAdd
        case headerDelete
        case headerReplace
        case bodyReplace

        var id: String { rawValue }

        var label: String {
            switch self {
            case .rewrite: String(localized: "Rewrite")
            case .headerAdd: String(localized: "Header Add")
            case .headerDelete: String(localized: "Header Delete")
            case .headerReplace: String(localized: "Header Replace")
            case .bodyReplace: String(localized: "Body Replace")
            }
        }

        var isRequestPhaseOnly: Bool { self == .rewrite }
    }

    private enum RewriteMode: String, CaseIterable, Identifiable {
        case transparent
        case redirect302
        case reject200Text
        case reject200Gif
        case reject200Data

        var id: String { rawValue }

        var label: String {
            switch self {
            case .transparent: String(localized: "Transparent")
            case .redirect302: String(localized: "302 Redirect")
            case .reject200Text: String(localized: "Reject Text")
            case .reject200Gif: String(localized: "Reject GIF")
            case .reject200Data: String(localized: "Reject Data")
            }
        }
    }

    var body: some View {
        Form {
            if !operationKind.isRequestPhaseOnly {
                Section {
                    Picker(selection: $phase) {
                        Text("Request").tag(MITMPhase.httpRequest)
                        Text("Response").tag(MITMPhase.httpResponse)
                    } label: {
                        TextWithColorfulIcon(title: "Phase", systemName: "moonphase.last.quarter", foregroundStyle: .white, backgroundStyle: Color.orange.gradient)
                    }
                    .pickerStyle(.segmented)
                }
            }
            Section {
                Picker(selection: $operationKind) {
                    ForEach(OperationKind.allCases) { kind in
                        Text(kind.label).tag(kind)
                    }
                } label: {
                    TextWithColorfulIcon(title: "Operation", systemName: "wrench.fill", foregroundStyle: .white, backgroundStyle: Color.purple.gradient)
                }
            }
            Section {
                field("URL Pattern", systemName: "asterisk", tint: .gray, text: $urlPattern, prompt: "^https://argsment\\.com/")
                switch operationKind {
                case .rewrite:
                    Picker(selection: $rewriteMode) {
                        ForEach(RewriteMode.allCases) { mode in
                            Text(mode.label).tag(mode)
                        }
                    } label: {
                        TextWithColorfulIcon(title: "Mode", systemName: "gearshape.fill", foregroundStyle: .white, backgroundStyle: Color.purple.gradient)
                    }
                    switch rewriteMode {
                    case .transparent, .redirect302:
                        field("URL", systemName: "link", tint: .blue, text: $rewriteURL, prompt: "https://argsment.com/anywhere")
                    case .reject200Text:
                        field("Body", systemName: "text.cursor", tint: .gray, text: $rejectText, prompt: "Success from Anywhere")
                    case .reject200Gif:
                        EmptyView()
                    case .reject200Data:
                        field("Data (Base64)", systemName: "cylinder.split.1x2.fill", tint: .gray, text: $rejectData, prompt: "QW55d2hlcmU=")
                    }
                case .headerAdd:
                    field("Header Name", systemName: "tag.fill", tint: .gray, text: $headerName, prompt: "User-Agent")
                    field("Header Value", systemName: "text.cursor", tint: .gray, text: $headerValue, prompt: "Anywhere")
                case .headerDelete:
                    field("Header Name", systemName: "tag.fill", tint: .gray, text: $headerName, prompt: "User-Agent")
                case .headerReplace:
                    field("Header Name", systemName: "tag.fill", tint: .gray, text: $headerName, prompt: "User-Agent")
                    field("Header Value", systemName: "text.cursor", tint: .gray, text: $headerValue, prompt: "Everywhere")
                case .bodyReplace:
                    field("Search", systemName: "magnifyingglass", tint: .gray, text: $searchText, prompt: "Anywhere")
                    field("Replacement", systemName: "text.cursor", tint: .gray, text: $replacement, prompt: "Everywhere")
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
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
                .disabled(editedRule == nil)
            }
        }
        .onAppear { loadInitial() }
    }

    private func field(_ title: String.LocalizationValue, systemName: String, tint: Color, text: Binding<String>, prompt: String) -> some View {
        TextField(text: text, prompt: Text(verbatim: prompt)) {
            TextWithColorfulIcon(title: title, systemName: systemName, foregroundStyle: .white, backgroundStyle: tint.gradient)
        }
        .autocorrectionDisabled()
    }

    // MARK: - Rule

    private var editedRule: MITMRule? {
        guard !urlPattern.isEmpty, Self.isRegularExpression(urlPattern), let operation else { return nil }
        return MITMRule(
            id: rule?.id ?? UUID(),
            phase: operationKind.isRequestPhaseOnly ? .httpRequest : phase,
            urlPattern: urlPattern,
            operation: operation
        )
    }

    private var operation: MITMOperation? {
        switch operationKind {
        case .rewrite:
            switch rewriteMode {
            case .transparent, .redirect302:
                let url = rewriteURL.trimmingCharacters(in: .whitespacesAndNewlines)
                guard let host = URLComponents(string: url)?.host, !host.isEmpty else { return nil }
                return .rewrite(rewriteMode == .transparent ? .transparent(url: url) : .redirect302(url: url))
            case .reject200Text:
                return .rewrite(.reject200Text(content: rejectText))
            case .reject200Gif:
                return .rewrite(.reject200Gif)
            case .reject200Data:
                return .rewrite(.reject200Data(base64: rejectData))
            }
        case .bodyReplace:
            guard !searchText.isEmpty, Self.isRegularExpression(searchText) else { return nil }
            return .bodyReplace(search: searchText, replacement: replacement)
        case .headerAdd:
            let name = headerName.trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty ? nil : .headerAdd(name: name, value: headerValue)
        case .headerDelete:
            let name = headerName.trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty ? nil : .headerDelete(name: name)
        case .headerReplace:
            let name = headerName.trimmingCharacters(in: .whitespacesAndNewlines)
            return name.isEmpty ? nil : .headerReplace(name: name, value: headerValue)
        }
    }

    private static func isRegularExpression(_ pattern: String) -> Bool {
        (try? NSRegularExpression(pattern: pattern)) != nil
    }

    private func save() {
        guard let editedRule else { return }
        onCommit(editedRule)
        dismiss()
    }

    private func loadInitial() {
        guard let rule else { return }
        phase = rule.phase
        urlPattern = rule.urlPattern
        switch rule.operation {
        case .rewrite(let action):
            operationKind = .rewrite
            switch action {
            case .transparent(let url):
                rewriteMode = .transparent
                rewriteURL = url
            case .redirect302(let url):
                rewriteMode = .redirect302
                rewriteURL = url
            case .reject200Text(let content):
                rewriteMode = .reject200Text
                rejectText = content
            case .reject200Gif:
                rewriteMode = .reject200Gif
            case .reject200Data(let base64):
                rewriteMode = .reject200Data
                rejectData = base64
            }
        case .headerAdd(let name, let value):
            operationKind = .headerAdd
            headerName = name
            headerValue = value
        case .headerDelete(let name):
            operationKind = .headerDelete
            headerName = name
        case .headerReplace(let name, let value):
            operationKind = .headerReplace
            headerName = name
            headerValue = value
        case .bodyReplace(let search, let replacement):
            operationKind = .bodyReplace
            searchText = search
            self.replacement = replacement
        case .script, .streamScript, .bodyJSON:
            break
        }
    }
}
