//
//  LogsTable.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

nonisolated struct LogRow: Identifiable, Sendable {
    let id: UUID
    let timestamp: Date
    let level: TunnelLogLevel
    let scope: String
    let subject: String
    let layer: String
    let headline: String
    let stack: [TracedError.Frame]
    let report: String
    let requestID: UUID?

    var severity: Int {
        switch level {
        case .info: 0
        case .warning: 1
        case .error: 2
        }
    }
}

struct LogsTable: View {
    let logs: [ActivityMonitorModel.Log]
    let searchText: String
    let focusedIDs: Set<UUID>
    let requestIDs: Set<UUID>
    @Binding var sortOrder: [KeyPathComparator<LogRow>]
    @Binding var showsDetails: Bool
    let showRequests: (Set<UUID>) -> Void

    @State private var selection = Set<LogRow.ID>()
    @AppStorage("activityMonitorLogColumns") private var columnCustomization: TableColumnCustomization<LogRow>

    var body: some View {
        let rows = rows
        Table(rows, selection: $selection, sortOrder: $sortOrder, columnCustomization: $columnCustomization) {
            TableColumn("Time", value: \.timestamp) { row in
                Text(row.timestamp, format: .dateTime.hour().minute().second())
                    .monospacedDigit()
            }
            .width(min: 84, ideal: 100, max: 140)
            .customizationID("time")

            TableColumn("Level", value: \.severity) { row in
                HStack(spacing: 6) {
                    Image(systemName: row.level.iconName)
                        .foregroundStyle(row.level.color)
                    Text(row.level.title)
                        .lineLimit(1)
                }
            }
            .width(min: 72, ideal: 88, max: 120)
            .customizationID("level")

            TableColumn("Category", value: \.scope)
                .width(min: 56, ideal: 80, max: 140)
                .customizationID("category")

            TableColumn("Subject", value: \.subject) { row in
                Text(row.subject)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(row.subject)
            }
            .width(min: 80, ideal: 160, max: 320)
            .customizationID("subject")

            TableColumn("Message", value: \.headline) { row in
                Text(row.headline)
                    .lineLimit(1)
                    .help(row.headline)
            }
            .customizationID("message")
            .disabledCustomizationBehavior(.visibility)
        }
        .contextMenu(forSelectionType: LogRow.ID.self) { ids in
            if !ids.isEmpty {
                Button("Copy", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text(for: ids, in: rows), forType: .string)
                }
                let requests = Set(rows.lazy.filter { ids.contains($0.id) }.compactMap(\.requestID))
                Button("Show Request", systemImage: "arrow.left.arrow.right") {
                    showRequests(requests)
                }
                .disabled(requests.isDisjoint(with: requestIDs))
            }
        } primaryAction: { _ in
            showsDetails = true
        }
        .onCopyCommand {
            selection.isEmpty ? [] : [NSItemProvider(object: text(for: selection, in: rows) as NSString)]
        }
        .inspector(isPresented: $showsDetails) {
            LogInspector(row: selection.count == 1 ? rows.first { selection.contains($0.id) } : nil)
                .inspectorColumnWidth(min: 220, ideal: 280, max: 440)
        }
    }

    private var rows: [LogRow] {
        var rows = logs.reversed().map {
            LogRow(id: $0.id, timestamp: $0.timestamp, level: $0.level, scope: $0.scope, subject: $0.subject, layer: $0.layer, headline: $0.headline, stack: $0.stack, report: $0.report, requestID: $0.requestID)
        }
        if !focusedIDs.isEmpty {
            rows.removeAll { row in
                row.requestID.map(focusedIDs.contains) != true
            }
        }
        if !searchText.isEmpty {
            rows.removeAll { row in
                ![row.scope, row.subject, row.layer, row.headline].contains { $0.localizedStandardContains(searchText) }
            }
        }
        rows.sort(using: sortOrder)
        return rows
    }

    private func text(for ids: Set<LogRow.ID>, in rows: [LogRow]) -> String {
        rows.filter { ids.contains($0.id) }.map(\.formatted).joined(separator: "\n")
    }
}

private extension LogRow {
    var formatted: String {
        let time = timestamp.formatted(.dateTime.hour().minute().second())
        let level = switch level {
        case .info: "INFO"
        case .warning: "WARN"
        case .error: "ERROR"
        }
        return "\(time) [\(level)] \(report)"
    }
}

extension TunnelLogLevel {
    var title: String {
        switch self {
        case .info: String(localized: "Info")
        case .warning: String(localized: "Warning")
        case .error: String(localized: "Error")
        }
    }

    var iconName: String {
        switch self {
        case .info: "info.circle.fill"
        case .warning: "exclamationmark.triangle.fill"
        case .error: "xmark.circle.fill"
        }
    }

    var color: Color {
        switch self {
        case .info: .secondary
        case .warning: .orange
        case .error: .red
        }
    }
}
