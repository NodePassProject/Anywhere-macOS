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

struct RequestFocus: Identifiable, Hashable {
    let id: UUID
    let title: String
}

struct ActivityMonitorView: View {
    static let windowID = "activity-monitor"

    @Environment(TunnelController.self) private var tunnel

    @State private var model = ActivityMonitorModel()
    @State private var tab = UserDefaults.standard.string(forKey: "initialActivityMonitorTab").flatMap(ActivityMonitorTab.init(rawValue:)) ?? .requests
    @State private var searchText = ""
    @State private var focus: [RequestFocus] = []
    @State private var requestSortOrder = [KeyPathComparator(\RequestRow.timestamp, order: .reverse)]
    @State private var logSortOrder = [KeyPathComparator(\LogRow.timestamp, order: .reverse)]
    
    @State private var showsLogDetails = false

    var body: some View {
        content
            .frame(minWidth: 640, minHeight: 320)
            .navigationSubtitle(subtitle)
            .searchable(text: $searchText, tokens: $focus, placement: .toolbar) { focus in
                Label(focus.title, systemImage: "scope")
            }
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
                if tab == .logs {
                    ToolbarItem {
                        Button("Details", systemImage: "sidebar.trailing") {
                            showsLogDetails.toggle()
                        }
                        .help("Details")
                    }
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
        let focusedIDs = Set(focus.map(\.id))
        switch tab {
        case .requests:
            RequestsTable(
                requests: model.requests,
                searchText: searchText,
                focusedIDs: focusedIDs,
                loggedIDs: Set(model.logs.compactMap(\.requestID)),
                sortOrder: $requestSortOrder
            ) { ids in
                show(ids, in: .logs)
            }
        case .logs:
            LogsTable(
                logs: model.logs,
                searchText: searchText,
                focusedIDs: focusedIDs,
                requestIDs: Set(model.requests.map(\.id)),
                sortOrder: $logSortOrder,
                showsDetails: $showsLogDetails
            ) { ids in
                show(ids, in: .requests)
            }
        }
    }

    private func show(_ ids: Set<UUID>, in tab: ActivityMonitorTab) {
        let focus = model.requests
            .filter { ids.contains($0.id) }
            .map { RequestFocus(id: $0.id, title: "\($0.host):\($0.port)") }
        guard !focus.isEmpty else { return }
        self.focus = focus
        searchText = ""
        self.tab = tab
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
