//
//  GatewayView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/19/26.
//

import SwiftUI
import AnywhereCore
import AnywhereData

struct GatewayView: View {
    @Environment(\.dismiss) private var dismiss

    @State private var isEnabled = AWCore.getGatewayModeEnabled()
    @State private var localAddresses: [String] = []
    @State private var showingScopeConflict = false

    var body: some View {
        Form {
            Section {
                Toggle(isOn: gatewayMode) {
                    TextWithColorfulIcon(title: "Gateway Mode", systemName: Tool.gateway.symbol, foregroundStyle: Color.blue.gradient, backgroundStyle: Color.white.gradient)
                }
            }
            Section {
                LabeledContent("Router") {
                    Text(verbatim: localAddresses.isEmpty ? "—" : localAddresses.joined(separator: ", "))
                        .textSelection(.enabled)
                }
                LabeledContent("DNS") {
                    Text(verbatim: TunnelAddress.gatewayDNS)
                        .textSelection(.enabled)
                }
            }
        }
        .formStyle(.grouped)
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
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .onAppear { loadInitial() }
        .alert("Gateway Mode", isPresented: $showingScopeConflict) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Gateway mode and Include All Networks can't be turned on at the same time.")
        }
    }

    private var gatewayMode: Binding<Bool> {
        Binding {
            isEnabled
        } set: { enabled in
            if enabled && AWCore.getTunnelIncludeAllNetworks() {
                showingScopeConflict = true
            } else {
                isEnabled = enabled
            }
        }
    }

    private func loadInitial() {
        localAddresses = Self.localNetworkAddresses()
    }

    private static func localNetworkAddresses() -> [String] {
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0, let first else { return [] }
        defer { freeifaddrs(first) }
        var addresses: [String] = []
        for entry in sequence(first: first, next: { $0.pointee.ifa_next }) {
            let flags = Int32(entry.pointee.ifa_flags)
            guard flags & IFF_UP != 0, flags & IFF_BROADCAST != 0,
                  String(cString: entry.pointee.ifa_name).hasPrefix("en"),
                  let address = entry.pointee.ifa_addr, address.pointee.sa_family == sa_family_t(AF_INET) else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let bytes = host.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
            addresses.append(String(decoding: bytes, as: UTF8.self))
        }
        return addresses
    }

    private func save() {
        guard isEnabled != AWCore.getGatewayModeEnabled() else { return }
        AWCore.setGatewayModeEnabled(isEnabled)
        AWNotificationCenter.post(.tunnelSettings)
    }
}
