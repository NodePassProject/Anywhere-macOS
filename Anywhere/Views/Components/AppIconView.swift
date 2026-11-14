//
//  AppIconView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI

struct AppIconView: View {
    let name: String

    init(_ name: String) {
        self.name = name
    }

    var body: some View {
        Image(name)
            .interpolation(.high)
            .resizable()
            .scaledToFit()
            .frame(width: 26, height: 26)
            .clipShape(.rect(cornerRadius: 7))
    }
}
