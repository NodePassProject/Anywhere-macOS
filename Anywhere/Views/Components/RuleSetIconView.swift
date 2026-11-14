//
//  RuleSetIconView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI

struct RuleSetIconView: View {
    @Environment(\.colorScheme) private var colorScheme

    let iconLight: Data?
    let iconDark: Data?

    private var iconData: Data? {
        switch colorScheme {
        case .dark: iconDark ?? iconLight
        default: iconLight ?? iconDark
        }
    }

    var body: some View {
        if let icon = iconData, let image = NSImage(data: icon) {
            Image(nsImage: image)
                .interpolation(.high)
                .resizable()
                .scaledToFit()
                .frame(width: 26, height: 26)
                .clipShape(.rect(cornerRadius: 7))
        } else {
            Image(systemName: "list.bullet.rectangle")
                .foregroundStyle(.secondary)
                .frame(width: 26, height: 26)
        }
    }
}
