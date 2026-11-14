//
//  ActivityMonitorView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

enum ActivityMonitorTab: String, CaseIterable, Identifiable {
    case requests
    case logs

    var id: Self { self }

    var title: String {
        switch self {
        case .requests: String(localized: "Requests")
        case .logs: String(localized: "Logs")
        }
    }
}

struct ActivityMonitorView: View {
    static let windowID = "activity-monitor"

    @Environment(TunnelController.self) private var tunnel

    @State private var model = ActivityMonitorModel()
    @State private var tab = UserDefaults.standard.string(forKey: "initialActivityMonitorTab").flatMap(ActivityMonitorTab.init(rawValue:)) ?? .requests
    @State private var searchText = ""
    @State private var requestSortOrder = [KeyPathComparator(\RequestRow.timestamp, order: .reverse)]
    @State private var logSortOrder = [KeyPathComparator(\LogRow.timestamp, order: .reverse)]

    var body: some View {
        content
            .frame(minWidth: 640, minHeight: 320)
            .navigationSubtitle(subtitle)
            .searchable(text: $searchText, placement: .toolbar)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Picker("View", selection: $tab) {
                        ForEach(ActivityMonitorTab.allCases) { tab in
                            Text(tab.title).tag(tab)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                ToolbarItem {
                    Button("Clear", systemImage: "trash", action: clear)
                        .help("Clear")
                        .disabled(isEmpty)
                }
            }
            .task {
                while !Task.isCancelled {
                    await model.poll(using: tunnel)
                    try? await Task.sleep(for: .seconds(1))
                }
            }
    }

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .requests:
            RequestsTable(requests: model.requests, searchText: searchText, sortOrder: $requestSortOrder)
        case .logs:
            LogsTable(logs: model.logs, searchText: searchText, sortOrder: $logSortOrder)
        }
    }

    private var subtitle: String {
        switch tab {
        case .requests: String(localized: "\(model.requests.count) request(s)")
        case .logs: String(localized: "\(model.logs.count) log(s)")
        }
    }

    private var isEmpty: Bool {
        switch tab {
        case .requests: model.requests.isEmpty
        case .logs: model.logs.isEmpty
        }
    }

    private func clear() {
        switch tab {
        case .requests: model.clearRequests()
        case .logs: model.clearLogs()
        }
    }
}
