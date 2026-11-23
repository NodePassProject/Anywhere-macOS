//
//  MenuRowView.swift
//  Anywhere
//
//  Created by NodePassProject on 11/16/26.
//

import AppKit

final class MenuRowView: NSView {
    enum Accessory: Equatable {
        case none
        case badge(String, NSColor)
        case progress
    }

    private let dismissesMenu: Bool
    private let accessoryProvider: (() -> Accessory)?
    private var accessory: Accessory = .none
    private let highlightView = NSVisualEffectView()
    private let checkmarkView = NSImageView()
    private let titleField = NSTextField(labelWithString: "")
    private let badgeView = BadgeView()
    private var progressIndicator: NSProgressIndicator?
    private var isHighlighted = false
    private var isClaimingFirstResponder = false

    private enum Metrics {
        static let rowHeight: CGFloat = 24
        static let highlightInset: CGFloat = 5
        static let highlightCornerRadius: CGFloat = 8
        static let checkmarkLeading: CGFloat = 11.5
        static let titleLeading: CGFloat = 15
        static let stateColumnWidth: CGFloat = 12
        static let trailing: CGFloat = 17
        static let accessorySpacing: CGFloat = 12
        static let reservedAccessoryWidth: CGFloat = 64
        static let disabledBadgeOpacity: CGFloat = 0.5
    }

    init(title: String, dismissesMenu: Bool = true, accessory accessoryProvider: (() -> Accessory)? = nil) {
        self.dismissesMenu = dismissesMenu
        self.accessoryProvider = accessoryProvider
        super.init(frame: .zero)
        autoresizingMask = .width

        highlightView.material = .selection
        highlightView.state = .active
        highlightView.isEmphasized = true
        highlightView.wantsLayer = true
        highlightView.layer?.cornerRadius = Metrics.highlightCornerRadius
        highlightView.layer?.cornerCurve = .continuous
        highlightView.isHidden = true

        checkmarkView.image = NSImage(systemSymbolName: "checkmark", accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 11, weight: .semibold))
        checkmarkView.sizeToFit()

        titleField.font = .menuFont(ofSize: 0)
        titleField.stringValue = title
        titleField.lineBreakMode = .byTruncatingTail

        for subview in [highlightView, checkmarkView, titleField, badgeView] {
            addSubview(subview)
        }

        let width = Metrics.titleLeading + Metrics.stateColumnWidth + ceil(titleField.intrinsicContentSize.width)
            + Metrics.accessorySpacing + Metrics.reservedAccessoryWidth + Metrics.trailing
        frame.size = NSSize(width: width, height: Metrics.rowHeight)

        setAccessibilityElement(true)
        setAccessibilityRole(.menuItem)
        setAccessibilityLabel(title)
        updateAppearance()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Layout

    override func layout() {
        super.layout()
        let accessory = accessoryProvider?() ?? .none
        if accessory != self.accessory {
            self.accessory = accessory
            updateAccessory()
        }

        let hasStateColumn = enclosingMenuItem?.menu?.items.contains { $0.state != .off } ?? false
        let titleLeading = Metrics.titleLeading + (hasStateColumn ? Metrics.stateColumnWidth : 0)
        let trailingEdge = bounds.width - Metrics.trailing

        highlightView.frame = bounds.insetBy(dx: Metrics.highlightInset, dy: 0)
        place(checkmarkView, x: Metrics.checkmarkLeading, width: checkmarkView.frame.width)

        var accessoryWidth: CGFloat = 0
        if case .progress = accessory, let progressIndicator {
            accessoryWidth = progressIndicator.frame.width
            place(progressIndicator, x: trailingEdge - accessoryWidth, width: accessoryWidth)
        } else if case .badge = accessory {
            accessoryWidth = badgeView.fittingWidth
            place(badgeView, x: trailingEdge - accessoryWidth, width: accessoryWidth)
        }

        let titleTrailing = accessoryWidth > 0 ? trailingEdge - accessoryWidth - Metrics.accessorySpacing : trailingEdge
        place(titleField, x: titleLeading, width: max(0, titleTrailing - titleLeading))
    }

    private func place(_ view: NSView, x: CGFloat, width: CGFloat) {
        let height = view is NSTextField ? view.intrinsicContentSize.height : view.frame.height
        let isRightToLeft = userInterfaceLayoutDirection == .rightToLeft
        view.frame = NSRect(
            x: isRightToLeft ? bounds.width - x - width : x,
            y: (bounds.height - height) / 2,
            width: width,
            height: height
        )
    }

    // MARK: - Appearance

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        isHighlighted = false
        needsLayout = true
        updateAppearance()
    }

    override func draw(_ dirtyRect: NSRect) {
        let highlighted = enclosingMenuItem?.isHighlighted ?? false
        guard highlighted != isHighlighted else { return }
        isHighlighted = highlighted
        updateAppearance()
        if highlighted {
            DispatchQueue.main.async { [self] in claimFirstResponder() }
        }
    }

    private func updateAppearance() {
        let item = enclosingMenuItem
        let primaryColor: NSColor = if item?.isEnabled == false {
            .disabledControlTextColor
        } else if isHighlighted {
            .selectedMenuItemTextColor
        } else {
            .labelColor
        }
        highlightView.isHidden = !isHighlighted
        checkmarkView.isHidden = item?.state != .on
        checkmarkView.contentTintColor = primaryColor
        titleField.textColor = primaryColor
        badgeView.alphaValue = item?.isEnabled == false ? Metrics.disabledBadgeOpacity : 1
        updateAccessory()
    }

    private func updateAccessory() {
        switch accessory {
        case .none:
            badgeView.isHidden = true
            progressIndicator?.stopAnimation(nil)
            setAccessibilityValue(nil)
        case .badge(let text, let color):
            badgeView.isHidden = false
            badgeView.text = text
            badgeView.color = color
            progressIndicator?.stopAnimation(nil)
            setAccessibilityValue(text)
        case .progress:
            badgeView.isHidden = true
            showProgressIndicator()
            setAccessibilityValue(nil)
        }
    }

    private func showProgressIndicator() {
        if progressIndicator == nil {
            let indicator = NSProgressIndicator()
            indicator.style = .spinning
            indicator.controlSize = .small
            indicator.isDisplayedWhenStopped = false
            indicator.sizeToFit()
            addSubview(indicator)
            progressIndicator = indicator
        }
        progressIndicator?.startAnimation(nil)
    }

    // MARK: - Activation

    override func mouseUp(with event: NSEvent) {
        activate()
    }

    override var acceptsFirstResponder: Bool { isClaimingFirstResponder }

    private func claimFirstResponder() {
        guard enclosingMenuItem?.isHighlighted == true else { return }
        isClaimingFirstResponder = true
        window?.makeFirstResponder(self)
        isClaimingFirstResponder = false
    }

    override func keyDown(with event: NSEvent) {
        if [36, 49, 76].contains(event.keyCode), enclosingMenuItem?.isHighlighted == true {
            activate()
        } else {
            super.keyDown(with: event)
        }
    }

    private func activate() {
        guard let item = enclosingMenuItem, item.isEnabled, let menu = item.menu else { return }
        if dismissesMenu {
            var rootMenu = menu
            while let supermenu = rootMenu.supermenu { rootMenu = supermenu }
            rootMenu.cancelTracking()
            menu.performActionForItem(at: menu.index(of: item))
        } else if let action = item.action {
            NSApp.sendAction(action, to: item.target, from: item)
        }
    }
}

private final class BadgeView: NSView {
    var text: String {
        get { label.stringValue }
        set { label.stringValue = newValue }
    }

    var color: NSColor = .clear {
        didSet { needsDisplay = true }
    }

    var fittingWidth: CGFloat {
        ceil(label.cell?.cellSize.width ?? 0) + Self.horizontalPadding * 2
    }

    private let label = NSTextField(labelWithString: "")
    private static let height: CGFloat = 16
    private static let horizontalPadding: CGFloat = 3
    private static let fontSize: CGFloat = 10

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 0, height: Self.height))
        label.font = .monospacedDigitSystemFont(ofSize: Self.fontSize, weight: .medium)
        label.textColor = .white
        label.alignment = .center
        addSubview(label)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layout() {
        super.layout()
        let labelHeight = label.intrinsicContentSize.height
        label.frame = NSRect(x: 0, y: (bounds.height - labelHeight) / 2, width: bounds.width, height: labelHeight)
    }

    override func draw(_ dirtyRect: NSRect) {
        color.setFill()
        NSBezierPath(roundedRect: bounds, xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
    }
}
