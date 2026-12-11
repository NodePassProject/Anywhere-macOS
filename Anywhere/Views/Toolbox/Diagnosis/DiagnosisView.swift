//
//  DiagnosisView.swift
//  Anywhere
//
//  Created by NodePassProject on 12/10/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

private enum DiagnosisPane: CaseIterable, Identifiable {
    case activityMonitor
    case throughputTest

    var id: Self { self }

    var title: String.LocalizationValue {
        switch self {
        case .activityMonitor: "Activity Monitor"
        case .throughputTest: "Throughput Test"
        }
    }

    var symbol: String {
        switch self {
        case .activityMonitor: "waveform.path.ecg"
        case .throughputTest: "speedometer"
        }
    }

    var foregroundStyle: AnyShapeStyle {
        switch self {
        case .activityMonitor: AnyShapeStyle(Color.green.gradient)
        case .throughputTest: AnyShapeStyle(Color.white)
        }
    }

    var backgroundStyle: AnyShapeStyle {
        switch self {
        case .activityMonitor: AnyShapeStyle(Color.black.gradient)
        case .throughputTest: AnyShapeStyle(Color.blue.gradient)
        }
    }
}

struct DiagnosisView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openWindow) private var openWindow

    @State private var selectedPane = DiagnosisPane.activityMonitor

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all)) {
            List(DiagnosisPane.allCases, selection: $selectedPane) { pane in
                TextWithColorfulIcon(title: pane.title, systemName: pane.symbol, foregroundStyle: pane.foregroundStyle, backgroundStyle: pane.backgroundStyle)
            }
            .sheetSplitViewSidebarWidth()
            .toolbar(removing: .sidebarToggle)
        } detail: {
            Group {
                switch selectedPane {
                case .activityMonitor:
                    Button("Open Activity Monitor") {
                        openWindow(id: ActivityMonitorView.windowID)
                        dismiss()
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                case .throughputTest:
                    Form {
                        ThroughputTestView()
                    }
                    .formStyle(.grouped)
                }
            }
            .sheetSplitViewDetailWidth()
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .sheetSplitViewFrame()
    }
}
