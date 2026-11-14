//
//  ConnectionIndicator.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI
import AppKit
import NetworkExtension
import AnywhereData

extension NEVPNStatus {
    var indicatorColor: Color {
        if self == .connected { return .green }
        if isTransitioning { return .orange }
        return .gray.opacity(0.8)
    }

    var menuIndicatorImage: NSImage {
        let side: CGFloat = 16
        let diameter: CGFloat = 8
        let color = NSColor(indicatorColor)
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let inset = (side - diameter) / 2
            color.setFill()
            NSBezierPath(ovalIn: rect.insetBy(dx: inset, dy: inset)).fill()
            return true
        }
        image.isTemplate = false
        return image
    }
}
