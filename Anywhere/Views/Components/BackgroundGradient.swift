//
//  BackgroundGradient.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import SwiftUI

struct BackgroundGradient: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(AppSettings.self) private var settings

    var body: some View {
        LinearGradient(
            colors: settings.theme.homeBackground(for: colorScheme),
            startPoint: .top,
            endPoint: .bottom
        )
    }
}
