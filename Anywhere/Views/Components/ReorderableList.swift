//
//  ReorderableList.swift
//  Anywhere
//
//  Created by NodePassProject on 11/14/26.
//

import SwiftUI

private let rowHeight: CGFloat = 28
private let maximumVisibleRows = 10

struct ReorderableList<Item: Identifiable, Row: View>: View {
    private let items: [Item]
    @Binding private var selection: Item.ID?
    private let bar: AddRemoveBar?
    private let move: (IndexSet, Int) -> Void
    private let row: (Int, Item) -> Row

    init(
        _ items: [Item],
        selection: Binding<Item.ID?> = .constant(nil),
        bar: AddRemoveBar? = nil,
        move: @escaping (IndexSet, Int) -> Void,
        @ViewBuilder row: @escaping (Int, Item) -> Row
    ) {
        self.items = items
        _selection = selection
        self.bar = bar
        self.move = move
        self.row = row
    }

    private var height: CGFloat {
        let rows = min(items.count, maximumVisibleRows)
        return max(CGFloat(rows) * rowHeight, bar == nil ? rowHeight : 72)
    }

    var body: some View {
        List(selection: $selection) {
            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                row(index, item)
                    .tag(item.id)
            }
            .onMove(perform: move)
        }
        .listStyle(.plain)
        .alternatingRowBackgrounds(.disabled)
        .scrollContentBackground(.hidden)
        .environment(\.defaultMinListRowHeight, rowHeight)
        .frame(height: height)
        .padding(.bottom, bar == nil ? 0 : AddRemoveBar.height)
        .overlay(alignment: .bottom) {
            bar
        }
    }
}
