//
//  AppIcon.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import AppKit

enum AppIcon: String, CaseIterable, Identifiable {
    case `default` = "AppIcon"
    case classic = "AppIcon-Classic"
    case muted = "AppIcon-Muted"

    private static let defaultsKey = "appIcon"

    static var current: AppIcon {
        get {
            UserDefaults.standard.string(forKey: defaultsKey).flatMap(AppIcon.init(rawValue:)) ?? .default
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: defaultsKey)
            newValue.apply()
        }
    }

    var id: Self { self }

    var name: String {
        switch self {
        case .default: String(localized: "Default")
        case .classic: String(localized: "Classic")
        case .muted: String(localized: "Muted")
        }
    }

    var image: NSImage? {
        NSImage(named: rawValue)
    }

    func apply() {
        NSApplication.shared.applicationIconImage = self == .default ? nil : image
    }
}
