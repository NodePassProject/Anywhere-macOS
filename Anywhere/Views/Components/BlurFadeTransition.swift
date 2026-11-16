//
//  BlurFadeTransition.swift
//  Anywhere
//
//  Created by NodePassProject on 11/16/26.
//

import SwiftUI

struct BlurFadeTransition: Transition {
    private static let blurRadius: CGFloat = 10

    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .blur(radius: phase.isIdentity ? 0 : Self.blurRadius)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

extension AnyTransition {
    static var blurFade: AnyTransition { AnyTransition(BlurFadeTransition()) }
}
