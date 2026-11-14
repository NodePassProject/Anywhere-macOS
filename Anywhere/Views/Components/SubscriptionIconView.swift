//
//  SubscriptionIconView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI

struct SubscriptionIconView: View {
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
        if let icon = iconData, let image = SubscriptionIconCache.image(for: icon) {
            Image(nsImage: image)
                .interpolation(.high)
                .resizable()
                .scaledToFit()
                .frame(width: 16, height: 16)
                .clipShape(.rect(cornerRadius: 4))
        } else {
            Image(systemName: "globe")
                .frame(width: 16, height: 16)
        }
    }
}

private enum SubscriptionIconCache {
    static let cache = NSCache<NSData, NSImage>()

    static func image(for data: Data) -> NSImage? {
        let key = data as NSData
        if let cached = cache.object(forKey: key) {
            return cached
        }
        guard let image = NSImage(data: data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }
}
