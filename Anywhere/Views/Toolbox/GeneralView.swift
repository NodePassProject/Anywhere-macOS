//
//  GeneralView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/30/26.
//

import SwiftUI
import ServiceManagement

private enum GeneralPane: CaseIterable, Identifiable {
    case energy
    case shortcuts

    var id: Self { self }

    var title: String.LocalizationValue {
        switch self {
        case .energy: "Energy"
        case .shortcuts: "Keyboard Shortcuts"
        }
    }

    var symbol: String {
        switch self {
        case .energy: "bolt.fill"
        case .shortcuts: "keyboard.fill"
        }
    }

    var tint: Color {
        switch self {
        case .energy: .green
        case .shortcuts: .gray
        }
    }
}

struct GeneralView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(GlobalShortcutCenter.self) private var shortcutCenter

    @State private var selectedPane = GeneralPane.energy

    @State private var launchAtLogin = GeneralView.isLaunchAtLoginEnabled
    @State private var connectOnLaunch = LaunchConnector.isEnabled
    @State private var launchAtLoginError: String?
    @State private var shortcuts: [ShortcutAction: GlobalShortcut] = [:]
    @State private var recordingAction: ShortcutAction?

    private static var isLaunchAtLoginEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(GeneralPane.allCases, selection: $selectedPane) { pane in
                TextWithColorfulIcon(title: pane.title, systemName: pane.symbol, foregroundStyle: .white, backgroundStyle: pane.tint.gradient)
            }
            .sheetSplitViewSidebarWidth()
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                switch selectedPane {
                case .energy:
                    energySections
                case .shortcuts:
                    shortcutSections
                }
            }
            .formStyle(.grouped)
            .sheetSplitViewDetailWidth()
            .toolbar {
                if selectedPane == .shortcuts {
                    ToolbarItem {
                        Button("Reset") {
                            recordingAction = nil
                            shortcuts = [:]
                        }
                        .disabled(shortcuts.isEmpty)
                    }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        dismiss()
                    }
                    .keyboardShortcut(.cancelAction)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        if save() {
                            dismiss()
                        }
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .onAppear { shortcuts = shortcutCenter.shortcuts }
            .onChange(of: recordingAction) { _, recordingAction in
                shortcutCenter.isSuspended = recordingAction != nil
            }
            .onDisappear { shortcutCenter.isSuspended = false }
        }
        .sheetSplitViewFrame()
        .alert("Error", isPresented: Binding(
            get: { launchAtLoginError != nil },
            set: { if !$0 { launchAtLoginError = nil } }
        )) {
            Button("OK") { launchAtLoginError = nil }
        } message: {
            Text(launchAtLoginError ?? "")
        }
    }

    // MARK: - Energy

    private var energySections: some View {
        Section {
            Toggle(isOn: $launchAtLogin) {
                TextWithColorfulIcon(title: "Launch at Login", systemName: "lock.fill", foregroundStyle: .white, backgroundStyle: Color.black.gradient)
            }
            Toggle(isOn: $connectOnLaunch) {
                TextWithColorfulIcon(title: "Connect on Launch", systemName: "power", foregroundStyle: .white, backgroundStyle: Color.green.gradient)
            }
        }
    }

    // MARK: - Keyboard Shortcuts

    @ViewBuilder
    private var shortcutSections: some View {
        Section {
            ForEach(ShortcutAction.general, id: \.self) { action in
                shortcutRow(action)
            }
        }
        Section("Mode") {
            ForEach(ShortcutAction.modes, id: \.self) { action in
                shortcutRow(action)
            }
        }
    }

    private func shortcutRow(_ action: ShortcutAction) -> some View {
        LabeledContent(action.title) {
            ShortcutRecorder(
                shortcut: Binding {
                    shortcuts[action]
                } set: { newValue in
                    if let newValue {
                        shortcuts = shortcuts.filter { $0.value != newValue }
                    }
                    shortcuts[action] = newValue
                },
                isRecording: Binding {
                    recordingAction == action
                } set: { isRecording in
                    if isRecording {
                        recordingAction = action
                    } else if recordingAction == action {
                        recordingAction = nil
                    }
                }
            )
        }
    }

    // MARK: - Persistence

    private func save() -> Bool {
        LaunchConnector.isEnabled = connectOnLaunch
        shortcutCenter.shortcuts = shortcuts
        guard launchAtLogin != Self.isLaunchAtLoginEnabled else { return true }
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            return true
        } catch {
            selectedPane = .energy
            launchAtLogin = Self.isLaunchAtLoginEnabled
            launchAtLoginError = error.localizedDescription
            return false
        }
    }
}
