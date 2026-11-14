//
//  RequestsTable.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

nonisolated struct RequestRow: Identifiable, Sendable {
    let id: UUID
    let timestamp: Date
    let host: String
    let port: UInt16
    let protocolName: String
    let routeName: String
    let routeColor: Color
    let outboundName: String
    let ruleSetName: String

    func matches(_ query: String) -> Bool {
        [host, protocolName, routeName, outboundName, ruleSetName].contains { $0.localizedStandardContains(query) }
    }
}

struct RequestsTable: View {
    let requests: [ActivityMonitorModel.Request]
    let searchText: String
    @Binding var sortOrder: [KeyPathComparator<RequestRow>]

    @Environment(ConfigurationStore.self) private var configStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(ProxySelection.self) private var proxySelection

    @State private var selection = Set<RequestRow.ID>()
    @AppStorage("activityMonitorRequestColumns") private var columnCustomization: TableColumnCustomization<RequestRow>

    var body: some View {
        let rows = rows
        Table(rows, selection: $selection, sortOrder: $sortOrder, columnCustomization: $columnCustomization) {
            TableColumn("Time", value: \.timestamp) { row in
                Text(row.timestamp, format: .dateTime.hour().minute().second())
                    .monospacedDigit()
            }
            .width(min: 84, ideal: 100, max: 140)
            .customizationID("time")

            TableColumn("Host", value: \.host) { row in
                Text(row.host)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(row.host)
            }
            .width(min: 140, ideal: 220)
            .customizationID("host")
            .disabledCustomizationBehavior(.visibility)

            TableColumn("Port", value: \.port) { row in
                Text(String(row.port))
                    .monospacedDigit()
            }
            .width(min: 44, ideal: 52, max: 80)
            .customizationID("port")

            TableColumn("Protocol", value: \.protocolName)
                .width(min: 56, ideal: 64, max: 100)
                .customizationID("protocol")

            TableColumn("Route", value: \.routeName) { row in
                HStack(spacing: 6) {
                    Circle()
                        .fill(row.routeColor)
                        .frame(width: 7, height: 7)
                    Text(row.routeName)
                        .lineLimit(1)
                }
            }
            .width(min: 64, ideal: 76, max: 120)
            .customizationID("route")

            TableColumn("Outbound", value: \.outboundName) { row in
                Text(row.outboundName)
                    .lineLimit(1)
                    .help(row.outboundName)
            }
            .width(min: 80, ideal: 140)
            .customizationID("outbound")

            TableColumn("Rule Set", value: \.ruleSetName) { row in
                Text(row.ruleSetName)
                    .lineLimit(1)
                    .help(row.ruleSetName)
            }
            .width(min: 80, ideal: 140)
            .customizationID("ruleSet")
        }
        .contextMenu(forSelectionType: RequestRow.ID.self) { ids in
            if !ids.isEmpty {
                Button("Copy Host", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(hosts(for: ids, in: rows), forType: .string)
                }
            }
        }
        .onCopyCommand {
            selection.isEmpty ? [] : [NSItemProvider(object: hosts(for: selection, in: rows) as NSString)]
        }
    }

    private var rows: [RequestRow] {
        var rows = requests.reversed().map(row(for:))
        if !searchText.isEmpty {
            rows.removeAll { !$0.matches(searchText) }
        }
        rows.sort(using: sortOrder)
        return rows
    }

    private func row(for request: ActivityMonitorModel.Request) -> RequestRow {
        RequestRow(
            id: request.id,
            timestamp: request.timestamp,
            host: request.host,
            port: request.port,
            protocolName: protocolName(for: request.protocol),
            routeName: request.routeTarget.tagText,
            routeColor: request.routeTarget.tagColor,
            outboundName: request.routeTarget.outboundName(
                defaultRouteTarget: request.defaultRouteTarget,
                configStore: configStore,
                chainStore: chainStore,
                selection: proxySelection
            ) ?? "",
            ruleSetName: request.ruleSetName ?? ""
        )
    }

    private func protocolName(for protocol: ActivityMonitorModel.Request.`Protocol`) -> String {
        switch `protocol` {
        case .tcp: String(localized: "TCP")
        case .udp: String(localized: "UDP")
        case .quic: String(localized: "QUIC")
        case .unknown: ""
        }
    }

    private func hosts(for ids: Set<RequestRow.ID>, in rows: [RequestRow]) -> String {
        rows.filter { ids.contains($0.id) }.map(\.host).joined(separator: "\n")
    }
}
