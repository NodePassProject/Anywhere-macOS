//
//  GlobalShortcutCenter.swift
//  Anywhere
//
//  Created by NodePassProject on 11/23/26.
//

import AppKit
import Carbon.HIToolbox
import Observation

@Observable
final class GlobalShortcutCenter {
    var shortcuts: [ShortcutAction: GlobalShortcut] {
        didSet {
            guard shortcuts != oldValue else { return }
            GlobalShortcut.store(shortcuts)
            registerHotKeys()
        }
    }

    var isSuspended = false {
        didSet {
            guard isSuspended != oldValue else { return }
            registerHotKeys()
        }
    }

    @ObservationIgnored private let performer: ShortcutActionPerformer
    @ObservationIgnored private var hotKeys: [(action: ShortcutAction, reference: EventHotKeyRef)] = []

    private static let signature: OSType = 0x414E_5957
    private static weak var current: GlobalShortcutCenter?

    init(performer: ShortcutActionPerformer) {
        self.performer = performer
        shortcuts = GlobalShortcut.load()
        Self.current = self
        installEventHandler()
        registerHotKeys()
    }

    private func installEventHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetEventDispatcherTarget(), { _, event, _ in
            var hotKeyID = EventHotKeyID()
            let status = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard status == noErr else { return status }
            let (signature, index) = (hotKeyID.signature, Int(hotKeyID.id))
            return MainActor.assumeIsolated {
                GlobalShortcutCenter.current?.hotKeyPressed(signature: signature, index: index) == true
                    ? noErr
                    : OSStatus(eventNotHandledErr)
            }
        }, 1, &eventType, nil, nil)
    }

    private func registerHotKeys() {
        for hotKey in hotKeys {
            UnregisterEventHotKey(hotKey.reference)
        }
        hotKeys = []
        guard !isSuspended else { return }

        for (action, shortcut) in shortcuts {
            var reference: EventHotKeyRef?
            let status = RegisterEventHotKey(
                UInt32(shortcut.keyCode),
                shortcut.carbonModifiers,
                EventHotKeyID(signature: Self.signature, id: UInt32(hotKeys.count)),
                GetEventDispatcherTarget(),
                0,
                &reference
            )
            if status == noErr, let reference {
                hotKeys.append((action, reference))
            }
        }
    }

    private func hotKeyPressed(signature: OSType, index: Int) -> Bool {
        guard signature == Self.signature, hotKeys.indices.contains(index) else { return false }
        performer.perform(hotKeys[index].action)
        return true
    }
}
