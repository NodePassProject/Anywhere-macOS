//
//  FloatingPageSwitcher.swift
//  Anywhere
//
//  Created by NodePassProject on 11/12/26.
//

import SwiftUI

struct FloatingPageSwitcher: View {
    @Binding var selection: Page

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Namespace private var pills

    @State private var isExpanded = false
    @State private var hoveredPage: Page?
    @State private var expansionTask: Task<Void, Never>?
    @State private var bounces: [Page: Int] = [:]

    enum Metrics {
        static let cell: CGFloat = 40
        static let padding: CGFloat = 6
        static let rowSpacing: CGFloat = 4
        static let expandedRowWidth: CGFloat = 184
        static let edgeInset: CGFloat = 12
        static let cornerRadius: CGFloat = cell / 2 + padding
        static let collapsedFootprint: CGFloat = edgeInset + cell + padding * 2
        static let contentInset: CGFloat = collapsedFootprint + 12
    }

    private enum Timing {
        static let open: Duration = .milliseconds(70)
        static let close: Duration = .milliseconds(280)
    }

    var body: some View {
        VStack(spacing: Metrics.rowSpacing) {
            ForEach(Array(Page.allCases.enumerated()), id: \.element) { index, page in
                row(page, index: index)
            }
        }
        .padding(Metrics.padding)
        .glassEffect(.regular, in: .rect(cornerRadius: Metrics.cornerRadius))
        .padding(.leading, Metrics.edgeInset)
        .onHover(perform: scheduleExpansion)
        .accessibilityElement(children: .contain)
    }

    // MARK: - Rows

    private func row(_ page: Page, index: Int) -> some View {
        let isSelected = page == selection
        return Button {
            select(page)
        } label: {
            HStack(spacing: 0) {
                page.image(filled: isSelected)
                    .font(.system(size: 17, weight: .medium))
                    .contentTransition(.symbolEffect(.replace))
                    .symbolEffect(.bounce, value: bounces[page, default: 0])
                    .frame(width: Metrics.cell, height: Metrics.cell)

                Text(page.name)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.leading, 2)
                    .opacity(isExpanded ? 1 : 0)
                    .offset(x: isExpanded ? 0 : -8)
                    .animation(labelAnimation(index), value: isExpanded)

                Spacer(minLength: 12)

                Text(verbatim: "⌘\(index + 1)")
                    .font(.caption.weight(.medium).monospacedDigit())
                    .foregroundStyle(isSelected ? AnyShapeStyle(.white.opacity(0.75)) : AnyShapeStyle(.tertiary))
                    .fixedSize()
                    .padding(.trailing, 12)
                    .opacity(isExpanded ? 1 : 0)
                    .animation(labelAnimation(index), value: isExpanded)
            }
            .frame(width: isExpanded ? Metrics.expandedRowWidth : Metrics.cell, alignment: .leading)
            .clipped()
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: Metrics.cell / 2, style: .continuous)
                        .fill(Color.accentColor.gradient)
                        .shadow(color: Color.accentColor.opacity(0.35), radius: 6, y: 2)
                        .matchedGeometryEffect(id: "selection", in: pills)
                } else if hoveredPage == page {
                    RoundedRectangle(cornerRadius: Metrics.cell / 2, style: .continuous)
                        .fill(.primary.opacity(0.08))
                        .matchedGeometryEffect(id: "hover", in: pills)
                }
            }
            .contentShape(.rect(cornerRadius: Metrics.cell / 2))
        }
        .buttonStyle(PressableRowStyle())
        .keyboardShortcut(KeyEquivalent(Character(String(index + 1))), modifiers: .command)
        .onHover { hovering in
            withAnimation(reduceMotion ? nil : .snappy(duration: 0.2)) {
                if hovering {
                    hoveredPage = page
                } else if hoveredPage == page {
                    hoveredPage = nil
                }
            }
        }
        .help(page.name)
        .accessibilityLabel(page.name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    // MARK: - Behaviour

    private func select(_ page: Page) {
        guard page != selection else { return }
        if !reduceMotion {
            bounces[page, default: 0] += 1
        }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .snappy(duration: 0.32, extraBounce: 0.15)) {
            selection = page
        }
    }

    private func scheduleExpansion(_ expanded: Bool) {
        expansionTask?.cancel()
        guard expanded != isExpanded else { return }
        expansionTask = Task {
            try? await Task.sleep(for: expanded ? Timing.open : Timing.close)
            guard !Task.isCancelled else { return }
            withAnimation(expansionAnimation) {
                isExpanded = expanded
                if !expanded { hoveredPage = nil }
            }
        }
    }

    private var expansionAnimation: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(response: 0.38, dampingFraction: 0.78)
    }

    private func labelAnimation(_ index: Int) -> Animation {
        guard !reduceMotion else { return .easeInOut(duration: 0.2) }
        return isExpanded
            ? .smooth(duration: 0.26).delay(0.05 + 0.035 * Double(index))
            : .easeOut(duration: 0.1)
    }
}

private struct PressableRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.snappy(duration: 0.15), value: configuration.isPressed)
    }
}
