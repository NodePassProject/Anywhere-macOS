//
//  AddRemoveBar.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import SwiftUI

struct AddRemoveBar: View {
    static let height: CGFloat = 27

    private let isAddDisabled: Bool
    private let isRemoveDisabled: Bool
    private let add: () -> Void
    private let addMenu: AnyView?
    private let remove: () -> Void

    init(isAddDisabled: Bool = false, isRemoveDisabled: Bool = false, add: @escaping () -> Void, remove: @escaping () -> Void) {
        self.isAddDisabled = isAddDisabled
        self.isRemoveDisabled = isRemoveDisabled
        self.add = add
        self.addMenu = nil
        self.remove = remove
    }

    init(isAddDisabled: Bool = false, isRemoveDisabled: Bool = false, remove: @escaping () -> Void, @ViewBuilder addMenu: () -> some View) {
        self.isAddDisabled = isAddDisabled
        self.isRemoveDisabled = isRemoveDisabled
        self.add = {}
        self.addMenu = AnyView(addMenu())
        self.remove = remove
    }

    var body: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 0) {
                if let addMenu {
                    Menu {
                        addMenu
                    } label: {
                        Label("Add", systemImage: "plus")
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .disabled(isAddDisabled)
                } else {
                    Button("Add", systemImage: "plus", action: add)
                        .disabled(isAddDisabled)
                }
                Divider()
                    .frame(height: 14)
                Button("Delete", systemImage: "minus", action: remove)
                    .disabled(isRemoveDisabled)
                Spacer()
            }
            .labelStyle(AddRemoveBarLabelStyle())
            .buttonStyle(.borderless)
            .padding(.horizontal, 4)
            .frame(height: Self.height - 1)
            .background(.fill.quaternary)
        }
    }
}

private struct AddRemoveBarLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.icon
            .font(.system(size: 11, weight: .semibold))
            .frame(width: 24, height: 22)
            .contentShape(Rectangle())
    }
}
