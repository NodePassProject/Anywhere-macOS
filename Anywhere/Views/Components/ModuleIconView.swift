//
//  ModuleIconView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI

struct ModuleIconView: View {
    @Environment(\.colorScheme) private var colorScheme

    let iconLight: Data?
    let iconDark: Data?
    var size: CGFloat = 26
    var cornerRadius: CGFloat = 7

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
                .frame(width: size, height: size)
                .clipShape(.rect(cornerRadius: cornerRadius))
        } else {
            Image(systemName: "shippingbox")
                .font(.system(size: size * 0.6))
                .foregroundStyle(.secondary)
                .frame(width: size, height: size)
        }
    }
}
