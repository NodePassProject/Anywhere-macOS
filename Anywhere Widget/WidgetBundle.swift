//
//  AnywhereWidgetBundle.swift
//  Anywhere
//
//  Created by NodePassProject 11/14/26.
//

import WidgetKit
import SwiftUI
import AnywhereCore

@main
struct AnywhereWidgetBundle: WidgetBundle {
    var body: some Widget {
        VPNToggleControl()
        GlobalModeToggleControl()
        DirectModeToggleControl()
    }
}
