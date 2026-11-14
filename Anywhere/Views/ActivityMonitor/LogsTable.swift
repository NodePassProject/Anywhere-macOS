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
    let message: String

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
    @Binding var sortOrder: [KeyPathComparator<LogRow>]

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

            TableColumn("Message", value: \.message) { row in
                Text(row.message)
                    .lineLimit(1)
                    .help(row.message)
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
            }
        }
        .onCopyCommand {
            selection.isEmpty ? [] : [NSItemProvider(object: text(for: selection, in: rows) as NSString)]
        }
    }

    private var rows: [LogRow] {
        var rows = logs.reversed().map { LogRow(id: $0.id, timestamp: $0.timestamp, level: $0.level, message: $0.message) }
        if !searchText.isEmpty {
            rows.removeAll { !$0.message.localizedStandardContains(searchText) }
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
        return "\(time) [\(level)] \(message)"
    }
}

private extension TunnelLogLevel {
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
