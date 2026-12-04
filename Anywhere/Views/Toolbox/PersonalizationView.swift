//
//  PersonalizationView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private enum PersonalizationPane: CaseIterable, Identifiable {
    case appIcon
    case theme
    case shortcuts

    var id: Self { self }

    var title: String.LocalizationValue {
        switch self {
        case .appIcon: "App Icon"
        case .theme: "Theme"
        case .shortcuts: "Keyboard Shortcuts"
        }
    }

    var symbol: String {
        switch self {
        case .appIcon: "app.fill"
        case .theme: "paintbrush.fill"
        case .shortcuts: "keyboard.fill"
        }
    }

    var tint: Color {
        switch self {
        case .appIcon: .blue
        case .theme: .pink
        case .shortcuts: .gray
        }
    }
}

struct PersonalizationView: View {
    private static let windowAspectRatio: CGFloat = 860.0 / 580.0

    @Environment(\.dismiss) private var dismiss
    @Environment(AppSettings.self) private var settings
    @Environment(GlobalShortcutCenter.self) private var shortcutCenter

    @State private var selectedPane = PersonalizationPane.appIcon

    @State private var appIcon = AppIcon.current
    @State private var theme = Theme()
    @State private var shortcuts: [ShortcutAction: GlobalShortcut] = [:]
    @State private var recordingAction: ShortcutAction?

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(PersonalizationPane.allCases, selection: $selectedPane) { pane in
                TextWithColorfulIcon(title: pane.title, systemName: pane.symbol, foregroundStyle: .white, backgroundStyle: pane.tint.gradient)
            }
            .sheetSplitViewSidebarWidth()
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Form {
                switch selectedPane {
                case .appIcon:
                    appIconSections
                case .theme:
                    themeSections
                case .shortcuts:
                    shortcutSections
                }
            }
            .formStyle(.grouped)
            .sheetSplitViewDetailWidth()
            .toolbar {
                if selectedPane == .theme {
                    ToolbarItem {
                        Button("Reset") {
                            theme = Theme()
                        }
                        .disabled(theme == Theme())
                    }
                }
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
                        save()
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
            .onAppear { loadInitial() }
            .onChange(of: recordingAction) { _, recordingAction in
                shortcutCenter.isSuspended = recordingAction != nil
            }
            .onDisappear { shortcutCenter.isSuspended = false }
        }
        .sheetSplitViewFrame()
    }

    // MARK: - App Icon

    private var appIconSections: some View {
        Section {
            HStack(spacing: 24) {
                ForEach(AppIcon.allCases) { icon in
                    appIconButton(icon)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
    }

    private func appIconButton(_ icon: AppIcon) -> some View {
        let isSelected = icon == appIcon
        return Button {
            appIcon = icon
        } label: {
            VStack(spacing: 6) {
                Group {
                    if let image = icon.image {
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFit()
                    } else {
                        RoundedRectangle(cornerRadius: 14)
                            .fill(.quaternary)
                    }
                }
                .frame(width: 64, height: 64)
                .padding(4)
                .overlay {
                    RoundedRectangle(cornerRadius: 18)
                        .strokeBorder(Color.accentColor, lineWidth: 3)
                        .opacity(isSelected ? 1 : 0)
                }
                Text(icon.name)
                    .font(.caption)
                    .foregroundStyle(isSelected ? .primary : .secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Theme

    @ViewBuilder
    private var themeSections: some View {
        Section {
            Picker("Background", selection: $theme.backgroundStyle) {
                ForEach(Theme.BackgroundStyle.allCases) { style in
                    Text(style.title).tag(style)
                }
            }
        }
        if theme.backgroundStyle == .gradient {
            Section("Background (Light)") {
                ColorPicker("Top", selection: color(\.homeBackgroundLightStart, default: .homeBackgroundStart, in: .light), supportsOpacity: false)
                ColorPicker("Bottom", selection: color(\.homeBackgroundLightEnd, default: .homeBackgroundEnd, in: .light), supportsOpacity: false)
            }
            Section("Background (Dark)") {
                ColorPicker("Top", selection: color(\.homeBackgroundDarkStart, default: .homeBackgroundStart, in: .dark), supportsOpacity: false)
                ColorPicker("Bottom", selection: color(\.homeBackgroundDarkEnd, default: .homeBackgroundEnd, in: .dark), supportsOpacity: false)
            }
        }
        Section("Stat Card (Light)") {
            ColorPicker("Background", selection: color(\.statCardBackgroundLight, default: .statCardBackground, in: .light), supportsOpacity: true)
        }
        Section("Stat Card (Dark)") {
            ColorPicker("Background", selection: color(\.statCardBackgroundDark, default: .statCardBackground, in: .dark), supportsOpacity: true)
        }
        Section("Preview") {
            HStack {
                Spacer()
                swatch(title: "Light", colorScheme: .light)
                Spacer()
                swatch(title: "Dark", colorScheme: .dark)
                Spacer()
            }
            .padding(.vertical, 4)
        }
    }

    private func color(_ keyPath: WritableKeyPath<Theme, Color?>, default fallback: Color, in colorScheme: ColorScheme) -> Binding<Color> {
        Binding {
            theme[keyPath: keyPath] ?? Self.resolved(fallback, in: colorScheme)
        } set: { newValue in
            theme[keyPath: keyPath] = newValue
        }
    }

    private static func resolved(_ color: Color, in colorScheme: ColorScheme) -> Color {
        var environment = EnvironmentValues()
        environment.colorScheme = colorScheme
        return Color(color.resolve(in: environment))
    }

    private func swatch(title: LocalizedStringKey, colorScheme: ColorScheme) -> some View {
        let size = CGSize(width: 170, height: 170 / Self.windowAspectRatio)
        return VStack {
            RoundedRectangle(cornerRadius: 16)
                .fill(swatchBackground(for: colorScheme))
                .frame(width: size.width, height: size.height)
                .overlay {
                    RoundedRectangle(cornerRadius: 16)
                        .strokeBorder(.quaternary, lineWidth: 0.5)
                }
                .overlay {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(theme.statCardBackground(for: colorScheme))
                        .frame(width: size.height * 0.5, height: size.height * 0.5)
                        .overlay {
                            Image(systemName: "textformat")
                        }
                }
                .environment(\.colorScheme, colorScheme)
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private func swatchBackground(for colorScheme: ColorScheme) -> AnyShapeStyle {
        switch theme.backgroundStyle {
        case .gradient:
            AnyShapeStyle(LinearGradient(colors: theme.homeBackground(for: colorScheme), startPoint: .top, endPoint: .bottom))
        case .material:
            AnyShapeStyle(.thinMaterial)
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

    private func loadInitial() {
        theme = settings.theme
        shortcuts = shortcutCenter.shortcuts
    }

    private func save() {
        settings.theme = theme
        shortcutCenter.shortcuts = shortcuts
        if appIcon != AppIcon.current {
            AppIcon.current = appIcon
        }
    }
}
