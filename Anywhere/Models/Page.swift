//
//  Page.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import SwiftUI

enum Page: String, Hashable, Identifiable, CaseIterable {
    case launchpad
    case dashboard
    case toolbox

    var id: Self { self }

    var name: String {
        switch self {
        case .launchpad: String(localized: "Launchpad")
        case .dashboard: String(localized: "Dashboard")
        case .toolbox: String(localized: "Toolbox")
        }
    }

    var symbol: String {
        switch self {
        case .launchpad: "anywhere"
        case .dashboard: "rectangle.3.group"
        case .toolbox: "latch.2.case"
        }
    }

    func image(filled: Bool) -> Image {
        switch self {
        case .launchpad:
            Image(filled ? "anywhere.fill" : "anywhere")
        case .dashboard, .toolbox:
            Image(systemName: filled ? "\(symbol).fill" : symbol)
        }
    }
}
