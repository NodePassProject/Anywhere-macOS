//
//  Theme.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI
import AnywhereCore

struct Theme: Equatable {
    enum BackgroundStyle: String, CaseIterable, Identifiable {
        case gradient
        case material

        var id: Self { self }

        var title: LocalizedStringKey {
            switch self {
            case .gradient: "Gradient"
            case .material: "System Material"
            }
        }
    }

    var backgroundStyle = BackgroundStyle.gradient
    var homeBackgroundLightStart: Color?
    var homeBackgroundLightEnd: Color?
    var homeBackgroundDarkStart: Color?
    var homeBackgroundDarkEnd: Color?
    var statCardBackgroundLight: Color?
    var statCardBackgroundDark: Color?

    func homeBackground(for colorScheme: ColorScheme) -> [Color] {
        switch colorScheme {
        case .dark:
            [homeBackgroundDarkStart ?? .homeBackgroundStart, homeBackgroundDarkEnd ?? .homeBackgroundEnd]
        default:
            [homeBackgroundLightStart ?? .homeBackgroundStart, homeBackgroundLightEnd ?? .homeBackgroundEnd]
        }
    }

    func statCardBackground(for colorScheme: ColorScheme) -> Color {
        switch colorScheme {
        case .dark: statCardBackgroundDark ?? .statCardBackground
        default: statCardBackgroundLight ?? .statCardBackground
        }
    }

    // MARK: - Persistence

    static func load() -> Theme {
        Theme(
            backgroundStyle: AWCore.getThemeBackgroundStyle().flatMap(BackgroundStyle.init(rawValue:)) ?? .gradient,
            homeBackgroundLightStart: color(.homeBackgroundLightStart),
            homeBackgroundLightEnd: color(.homeBackgroundLightEnd),
            homeBackgroundDarkStart: color(.homeBackgroundDarkStart),
            homeBackgroundDarkEnd: color(.homeBackgroundDarkEnd),
            statCardBackgroundLight: color(.statCardBackgroundLight),
            statCardBackgroundDark: color(.statCardBackgroundDark)
        )
    }

    func store() {
        AWCore.setThemeBackgroundStyle(backgroundStyle == .gradient ? nil : backgroundStyle.rawValue)
        AWCore.setThemeColorData(.homeBackgroundLightStart, homeBackgroundLightStart?.archivedData)
        AWCore.setThemeColorData(.homeBackgroundLightEnd, homeBackgroundLightEnd?.archivedData)
        AWCore.setThemeColorData(.homeBackgroundDarkStart, homeBackgroundDarkStart?.archivedData)
        AWCore.setThemeColorData(.homeBackgroundDarkEnd, homeBackgroundDarkEnd?.archivedData)
        AWCore.setThemeColorData(.statCardBackgroundLight, statCardBackgroundLight?.archivedData)
        AWCore.setThemeColorData(.statCardBackgroundDark, statCardBackgroundDark?.archivedData)
    }

    private static func color(_ slot: AWCore.ThemeColorSlot) -> Color? {
        AWCore.getThemeColorData(slot).flatMap(Color.init(archivedData:))
    }
}

private extension Color {
    var archivedData: Data? {
        try? NSKeyedArchiver.archivedData(withRootObject: NSColor(self), requiringSecureCoding: true)
    }

    init?(archivedData data: Data) {
        guard let nsColor = try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: data) else {
            return nil
        }
        self.init(nsColor: nsColor)
    }
}
