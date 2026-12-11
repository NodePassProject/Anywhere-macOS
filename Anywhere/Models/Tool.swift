//
//  Tool.swift
//  Anywhere
//
//  Created by NodePassProject on 11/12/26.
//

import SwiftUI

enum Tool: String, CaseIterable, Identifiable {
    case energy
    case data
    case personalization
    case tunnel
    case purify
    case routing
    case mitm
    case modules
    case gateway
    case certificates
    case scenes
    case diagnosis
    case license
    case about

    var id: Self { self }

    var name: String {
        switch self {
        case .energy: String(localized: "Energy")
        case .data: String(localized: "Data")
        case .personalization: String(localized: "Personalization")
        case .tunnel: String(localized: "Tunnel")
        case .purify: String(localized: "Purify")
        case .routing: String(localized: "Routing")
        case .mitm: String(localized: "MITM")
        case .modules: String(localized: "Modules")
        case .gateway: String(localized: "Gateway")
        case .certificates: String(localized: "Certificates")
        case .scenes: String(localized: "Scenes")
        case .diagnosis: String(localized: "Diagnosis")
        case .license: String(localized: "License")
        case .about: String(localized: "About")
        }
    }

    var summary: String {
        switch self {
        case .energy: String(localized: "Apply flexible power strategies")
        case .data: String(localized: "Manage your Anywhere data")
        case .personalization: String(localized: "Customize your Anywhere experience")
        case .tunnel: String(localized: "Configure how the tunnel operates")
        case .purify: String(localized: "Block unwanted traffic")
        case .routing: String(localized: "Control how your traffic is routed")
        case .mitm: String(localized: "Rewrite requests and responses in real time")
        case .modules: String(localized: "Extend Anywhere with versatile modules")
        case .gateway: String(localized: "Route other devices through this Mac")
        case .certificates: String(localized: "Manage the certificates you trust")
        case .scenes: String(localized: "Choose a mode for each network")
        case .diagnosis: String(localized: "Monitor and troubleshoot your connections")
        case .license: String(localized: "Unlock full Anywhere features")
        case .about: String(localized: "Learn more about Anywhere")
        }
    }

    var symbol: String {
        switch self {
        case .energy: "bolt.fill"
        case .data: "cylinder.split.1x2.fill"
        case .personalization: "paintpalette.fill"
        case .tunnel: "hammer.fill"
        case .purify: "drop.fill"
        case .routing: "arrow.triangle.branch"
        case .mitm: "key.horizontal.fill"
        case .modules: "shippingbox.fill"
        case .gateway: "wifi"
        case .certificates: "checkmark.seal.fill"
        case .scenes: "network"
        case .diagnosis: "stethoscope"
        case .license: "rosette"
        case .about: "info.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .energy: .green
        case .data: .gray
        case .personalization: .pink
        case .tunnel: .gray
        case .purify: .blue
        case .routing: .purple
        case .mitm: .teal
        case .modules: .orange
        case .gateway: .blue
        case .certificates: .green
        case .scenes: .blue
        case .diagnosis: .blue
        case .license: .indigo
        case .about: .gray
        }
    }

    var hasLightIcon: Bool {
        self == .gateway
    }
}

enum ToolSection: CaseIterable, Identifiable {
    case app
    case vpn
    case security
    case more

    var id: Self { self }

    var title: String {
        switch self {
        case .app: String(localized: "App")
        case .vpn: String(localized: "VPN")
        case .security: String(localized: "Security")
        case .more: String(localized: "More")
        }
    }

    var tools: [Tool] {
        switch self {
        case .app: [.energy, .data, .personalization]
        case .vpn: [.tunnel, .purify, .routing, .mitm, .modules, .gateway]
        case .security: [.certificates, .scenes]
        case .more: [.diagnosis, .license, .about]
        }
    }
}
