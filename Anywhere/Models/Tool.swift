//
//  Tool.swift
//  Anywhere
//
//  Created by NodePassProject on 11/12/26.
//

import SwiftUI

enum Tool: String, CaseIterable, Identifiable {
    case general
    case data
    case personalization
    case tunnel
    case purify
    case routing
    case mitm
    case modules
    case gateway
    case trustedCertificates
    case scenarioMode
    case diagnosis
    case about

    var id: Self { self }

    var name: String {
        switch self {
        case .general: String(localized: "General")
        case .data: String(localized: "Data")
        case .personalization: String(localized: "Personalization")
        case .tunnel: String(localized: "Tunnel")
        case .purify: String(localized: "Purify")
        case .routing: String(localized: "Routing")
        case .mitm: String(localized: "MITM")
        case .modules: String(localized: "Modules")
        case .gateway: String(localized: "Gateway")
        case .trustedCertificates: String(localized: "Trusted Certificates")
        case .scenarioMode: String(localized: "Scenario Mode")
        case .diagnosis: String(localized: "Diagnosis")
        case .about: String(localized: "About")
        }
    }

    var summary: String {
        switch self {
        case .general: String(localized: "Manage your overall setup and preferences for Anywhere")
        case .data: String(localized: "Manage your Anywhere data")
        case .personalization: String(localized: "Customize your Anywhere experience")
        case .tunnel: String(localized: "Configure how the tunnel operates")
        case .purify: String(localized: "Block unwanted traffic")
        case .routing: String(localized: "Control how your traffic is routed")
        case .mitm: String(localized: "Rewrite requests and responses in real time")
        case .modules: String(localized: "Extend Anywhere with versatile modules")
        case .gateway: String(localized: "Route other devices through this Mac")
        case .trustedCertificates: String(localized: "Manage the certificates you trust")
        case .scenarioMode: String(localized: "Choose a mode for each network")
        case .diagnosis: String(localized: "Monitor and troubleshoot your connections")
        case .about: String(localized: "Learn more about Anywhere")
        }
    }

    var symbol: String {
        switch self {
        case .general: "gear"
        case .data: "cylinder.split.1x2.fill"
        case .personalization: "paintpalette.fill"
        case .tunnel: "hammer.fill"
        case .purify: "drop.fill"
        case .routing: "arrow.triangle.branch"
        case .mitm: "key.horizontal.fill"
        case .modules: "shippingbox.fill"
        case .gateway: "wifi"
        case .trustedCertificates: "checkmark.seal.fill"
        case .scenarioMode: "network"
        case .diagnosis: "stethoscope"
        case .about: "info.circle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .general: .gray
        case .data: .gray
        case .personalization: .pink
        case .tunnel: .gray
        case .purify: .blue
        case .routing: .purple
        case .mitm: .teal
        case .modules: .orange
        case .gateway: .blue
        case .trustedCertificates: .green
        case .scenarioMode: .blue
        case .diagnosis: .blue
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
        case .app: [.general, .data, .personalization]
        case .vpn: [.tunnel, .purify, .routing, .mitm, .modules, .gateway]
        case .security: [.trustedCertificates, .scenarioMode]
        case .more: [.diagnosis, .about]
        }
    }
}
