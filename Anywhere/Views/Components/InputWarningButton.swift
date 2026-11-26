//
//  InputWarningButton.swift
//  Anywhere
//
//  Created by NodePassProject on 11/26/26.
//

import SwiftUI

struct InputWarningButton: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey

    @State private var isPresented = false

    var body: some View {
        Button(title, systemImage: "exclamationmark.triangle.fill") {
            isPresented = true
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.plain)
        .foregroundStyle(.orange)
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
    }
}
