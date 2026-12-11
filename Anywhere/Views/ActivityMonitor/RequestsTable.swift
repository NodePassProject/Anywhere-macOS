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
    let process: SourceProcess?
    let device: String?
    let host: String
    let port: UInt16
    let protocolName: String
    let state: TunnelRequestState
    let failed: Bool
    let stateName: String
    let closeReason: String
    let bytesOut: Int64
    let bytesIn: Int64
    let routeName: String
    let routeColor: Color
    let outboundName: String
    let ruleSetName: String

    var sourceName: String { process?.name ?? device ?? "" }

    var stateRank: Int {
        switch state {
        case .connecting: 0
        case .established: 1
        case .closed: failed ? 3 : 2
        }
    }

    var stateColor: Color {
        switch state {
        case .connecting: .orange
        case .established: .green
        case .closed: failed ? .red : .gray
        }
    }

    func matches(_ query: String) -> Bool {
        [sourceName, host, protocolName, stateName, routeName, outboundName, ruleSetName, closeReason].contains { $0.localizedStandardContains(query) }
    }
}

private final class ProcessIconCache {
    private var icons: [String: NSImage] = [:]

    func icon(forFileAt path: String) -> NSImage {
        if let icon = icons[path] { return icon }
        let icon = NSWorkspace.shared.icon(forFile: path)
        icons[path] = icon
        return icon
    }
}

struct RequestsTable: View {
    let requests: [ActivityMonitorModel.Request]
    let searchText: String
    let focusedIDs: Set<UUID>
    let loggedIDs: Set<UUID>
    @Binding var sortOrder: [KeyPathComparator<RequestRow>]
    let showLogs: (Set<UUID>) -> Void

    @Environment(ConfigurationStore.self) private var configStore
    @Environment(ChainStore.self) private var chainStore
    @Environment(ProxySelection.self) private var proxySelection
    
    
    @AppStorage("activityMonitorRequestColumns") private var columnCustomization: TableColumnCustomization<RequestRow>
    @State private var selection = Set<RequestRow.ID>()
    @State private var processIcons = ProcessIconCache()

    var body: some View {
        let rows = rows
        Table(rows, selection: $selection, sortOrder: $sortOrder, columnCustomization: $columnCustomization) {
            TableColumn("Time", value: \.timestamp) { row in
                Text(row.timestamp, format: .dateTime.hour().minute().second())
                    .monospacedDigit()
            }
            .width(min: 84, ideal: 100, max: 140)
            .customizationID("time")

            TableColumn("Source", value: \.sourceName) { row in
                if let process = row.process {
                    HStack(spacing: 6) {
                        Image(nsImage: processIcons.icon(forFileAt: process.representedPath))
                            .resizable()
                            .frame(width: 16, height: 16)
                        Text(process.name)
                            .lineLimit(1)
                    }
                } else if let device = row.device {
                    HStack(spacing: 6) {
                        Image(systemName: "laptopcomputer.and.iphone")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .frame(width: 16, height: 16)
                        Text(verbatim: device)
                            .lineLimit(1)
                    }
                }
            }
            .width(min: 80, ideal: 140)
            .customizationID("source")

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

            TableColumn("Status", value: \.stateRank) { row in
                HStack(spacing: 6) {
                    Circle()
                        .fill(row.stateColor)
                        .frame(width: 7, height: 7)
                    Text(row.stateName)
                        .lineLimit(1)
                }
            }
            .width(min: 72, ideal: 92, max: 140)
            .customizationID("status")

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

            Group {
                TableColumn("Outbound", value: \RequestRow.outboundName) { row in
                    Text(row.outboundName)
                        .lineLimit(1)
                        .help(row.outboundName)
                }
                .width(min: 80, ideal: 140)
                .customizationID("outbound")

                TableColumn("Rule Set", value: \RequestRow.ruleSetName) { row in
                    Text(row.ruleSetName)
                        .lineLimit(1)
                        .help(row.ruleSetName)
                }
                .width(min: 80, ideal: 140)
                .customizationID("ruleSet")

                TableColumn("Upload", value: \RequestRow.bytesOut) { row in
                    Text(Formatting.formatBytes(row.bytesOut))
                        .monospacedDigit()
                }
                .width(min: 64, ideal: 80, max: 120)
                .customizationID("upload")

                TableColumn("Download", value: \RequestRow.bytesIn) { row in
                    Text(Formatting.formatBytes(row.bytesIn))
                        .monospacedDigit()
                }
                .width(min: 64, ideal: 80, max: 120)
                .customizationID("download")

                TableColumn("Close Reason", value: \RequestRow.closeReason) { row in
                    Text(row.closeReason)
                        .lineLimit(1)
                        .help(row.closeReason)
                }
                .width(min: 80, ideal: 200)
                .customizationID("closeReason")
            }
        }
        .contextMenu(forSelectionType: RequestRow.ID.self) { ids in
            if !ids.isEmpty {
                Button("Copy Host", systemImage: "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(hosts(for: ids, in: rows), forType: .string)
                }
                Button("Show Logs", systemImage: "list.bullet.rectangle") {
                    showLogs(ids)
                }
                .disabled(ids.isDisjoint(with: loggedIDs))
            }
        }
        .onCopyCommand {
            selection.isEmpty ? [] : [NSItemProvider(object: hosts(for: selection, in: rows) as NSString)]
        }
    }

    private var rows: [RequestRow] {
        var rows = requests.reversed().map(row(for:))
        if !focusedIDs.isEmpty {
            rows.removeAll { !focusedIDs.contains($0.id) }
        }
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
            process: request.process,
            device: request.device,
            host: request.host,
            port: request.port,
            protocolName: protocolName(for: request.protocol),
            state: request.state,
            failed: request.closeReason == .failed,
            stateName: request.closeReason == .failed ? String(localized: "Failed") : stateName(for: request.state),
            closeReason: closeReason(for: request),
            bytesOut: request.bytesOut,
            bytesIn: request.bytesIn,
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

    private func stateName(for state: TunnelRequestState) -> String {
        switch state {
        case .connecting: String(localized: "Connecting")
        case .established: String(localized: "Connected")
        case .closed: String(localized: "Closed")
        }
    }

    private func closeReason(for request: ActivityMonitorModel.Request) -> String {
        switch request.closeReason {
        case .failed: request.closeDetail.map { [request.closeLayer, $0].compactMap(\.self).joined(separator: " ") } ?? String(localized: "Failed")
        case .idleTimeout: String(localized: "Idle Timeout")
        case .pressure: String(localized: "Resource Limit")
        case nil: ""
        }
    }

    private func hosts(for ids: Set<RequestRow.ID>, in rows: [RequestRow]) -> String {
        rows.filter { ids.contains($0.id) }.map(\.host).joined(separator: "\n")
    }
}
