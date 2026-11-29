//
//  GlobalShortcut.swift
//  Anywhere
//
//  Created by NodePassProject on 11/23/26.
//

import AppKit
import Carbon.HIToolbox
import AnywhereCore

nonisolated enum ShortcutAction: Hashable {
    case toggleVPN
    case openAnywhere
    case openGatewayUtility
    case openActivityMonitor
    case setMode(ProxyMode)

    static let general: [ShortcutAction] = [.toggleVPN, .openAnywhere, .openGatewayUtility, .openActivityMonitor]
    static let modes: [ShortcutAction] = ProxyMode.allCases.map(ShortcutAction.setMode)

    var storageKey: String {
        switch self {
        case .toggleVPN: "toggleVPN"
        case .openAnywhere: "openAnywhere"
        case .openGatewayUtility: "openGatewayUtility"
        case .openActivityMonitor: "openActivityMonitor"
        case .setMode(let mode): "mode.\(mode.rawValue)"
        }
    }

    var title: String {
        switch self {
        case .toggleVPN: String(localized: "Toggle VPN")
        case .openAnywhere: String(localized: "Open Anywhere")
        case .openGatewayUtility: String(localized: "Gateway Utility")
        case .openActivityMonitor: String(localized: "Activity Monitor")
        case .setMode(let mode): mode.title
        }
    }
}

nonisolated struct GlobalShortcut: Codable, Hashable {
    private static let supportedModifiers: NSEvent.ModifierFlags = [.control, .option, .shift, .command]
    private static let defaultsKey = "globalShortcuts"

    let keyCode: UInt16
    private let modifiers: UInt
    let key: String

    var modifierFlags: NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: modifiers)
    }

    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection(Self.supportedModifiers)
        let key: String
        switch Int(event.keyCode) {
        case kVK_Delete:
            key = "\u{8}"
        case kVK_ForwardDelete:
            key = "\u{7F}"
        default:
            if let characters = event.charactersIgnoringModifiers,
               let scalar = characters.unicodeScalars.first, Self.appKitFunctionKeys.contains(Int(scalar.value)) {
                key = characters
            } else {
                key = event.characters(byApplyingModifiers: [])?.lowercased() ?? ""
            }
        }
        let isFunctionKey = key.unicodeScalars.first.map { Self.functionKeys.contains(Int($0.value)) } ?? false
        guard !key.isEmpty, isFunctionKey || !flags.isDisjoint(with: [.control, .option, .command]) else { return nil }

        self.keyCode = event.keyCode
        self.modifiers = flags.rawValue
        self.key = key
    }

    // MARK: - Display

    var displayString: String {
        let flags = modifierFlags
        var string = ""
        if flags.contains(.control) { string += "⌃" }
        if flags.contains(.option) { string += "⌥" }
        if flags.contains(.shift) { string += "⇧" }
        if flags.contains(.command) { string += "⌘" }
        return string + keyDisplayString
    }

    private static let appKitFunctionKeys = 0xF700...0xF8FF
    private static let functionKeys = NSF1FunctionKey...NSF20FunctionKey

    private var keyDisplayString: String {
        guard let scalar = key.unicodeScalars.first else { return "" }
        let value = Int(scalar.value)
        if Self.functionKeys.contains(value) {
            return "F\(value - NSF1FunctionKey + 1)"
        }
        return switch value {
        case 0x20: String(localized: "Space")
        case NSCarriageReturnCharacter: "↩"
        case NSEnterCharacter: "⌅"
        case NSTabCharacter: "⇥"
        case NSBackspaceCharacter: "⌫"
        case NSDeleteCharacter: "⌦"
        case 0x1B: "⎋"
        case NSUpArrowFunctionKey: "↑"
        case NSDownArrowFunctionKey: "↓"
        case NSLeftArrowFunctionKey: "←"
        case NSRightArrowFunctionKey: "→"
        case NSHomeFunctionKey: "↖"
        case NSEndFunctionKey: "↘"
        case NSPageUpFunctionKey: "⇞"
        case NSPageDownFunctionKey: "⇟"
        default: key.uppercased()
        }
    }

    // MARK: - Hot Key

    var carbonModifiers: UInt32 {
        let flags = modifierFlags
        var carbon = 0
        if flags.contains(.control) { carbon |= controlKey }
        if flags.contains(.option) { carbon |= optionKey }
        if flags.contains(.shift) { carbon |= shiftKey }
        if flags.contains(.command) { carbon |= cmdKey }
        return UInt32(carbon)
    }

    // MARK: - Persistence

    static func load() -> [ShortcutAction: GlobalShortcut] {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let stored = try? JSONDecoder().decode([String: GlobalShortcut].self, from: data) else { return [:] }
        var shortcuts: [ShortcutAction: GlobalShortcut] = [:]
        for action in ShortcutAction.general + ShortcutAction.modes {
            shortcuts[action] = stored[action.storageKey]
        }
        return shortcuts
    }

    static func store(_ shortcuts: [ShortcutAction: GlobalShortcut]) {
        guard !shortcuts.isEmpty else {
            UserDefaults.standard.removeObject(forKey: defaultsKey)
            return
        }
        let stored = Dictionary(uniqueKeysWithValues: shortcuts.map { ($0.key.storageKey, $0.value) })
        UserDefaults.standard.set(try? JSONEncoder().encode(stored), forKey: defaultsKey)
    }
}
