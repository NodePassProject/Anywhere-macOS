//
//  SheetSplitViewLayout.swift
//  Anywhere
//
//  Created by NodePassProject on 11/16/26.
//

import SwiftUI

enum SheetSplitViewLayout {
    static let width: CGFloat = 680
    static let height: CGFloat = 480

    static let sidebarMinWidth: CGFloat = 200
    static let sidebarIdealWidth: CGFloat = 230
    static let sidebarMaxWidth: CGFloat = 260
}

extension View {
    func sheetSplitViewFrame() -> some View {
        frame(width: SheetSplitViewLayout.width, height: SheetSplitViewLayout.height)
    }

    func sheetSplitViewSidebarWidth() -> some View {
        navigationSplitViewColumnWidth(
            min: SheetSplitViewLayout.sidebarMinWidth,
            ideal: SheetSplitViewLayout.sidebarIdealWidth,
            max: SheetSplitViewLayout.sidebarMaxWidth
        )
    }

    func sheetSplitViewDetailWidth() -> some View {
        navigationSplitViewColumnWidth(
            min: SheetSplitViewLayout.width - SheetSplitViewLayout.sidebarMaxWidth,
            ideal: SheetSplitViewLayout.width - SheetSplitViewLayout.sidebarIdealWidth,
            max: SheetSplitViewLayout.width - SheetSplitViewLayout.sidebarMinWidth
        )
    }
}
