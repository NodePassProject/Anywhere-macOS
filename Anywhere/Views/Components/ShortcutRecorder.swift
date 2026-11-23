//
//  ShortcutRecorder.swift
//  Anywhere
//
//  Created by NodePassProject on 11/23/26.
//

import SwiftUI
import Carbon.HIToolbox

struct ShortcutRecorder: View {
    @Binding var shortcut: GlobalShortcut?
    @Binding var isRecording: Bool

    @State private var monitor: Any?

    var body: some View {
        HStack(spacing: 6) {
            if shortcut != nil && !isRecording {
                Button("Clear", systemImage: "xmark.circle.fill") {
                    shortcut = nil
                }
                .buttonStyle(.plain)
                .labelStyle(.iconOnly)
                .foregroundStyle(.secondary)
            }
            Button {
                isRecording.toggle()
            } label: {
                Text(title)
                    .foregroundStyle(isRecording ? .secondary : .primary)
                    .frame(minWidth: 110)
            }
        }
        .onChange(of: isRecording) { _, isRecording in
            if isRecording {
                startMonitoring()
            } else {
                stopMonitoring()
            }
        }
        .onDisappear {
            stopMonitoring()
            isRecording = false
        }
    }

    private var title: String {
        if isRecording {
            String(localized: "Press Shortcut")
        } else {
            shortcut?.displayString ?? String(localized: "Record Shortcut")
        }
    }

    private func startMonitoring() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handle(event)
            return nil
        }
    }

    private func stopMonitoring() {
        guard let monitor else { return }
        NSEvent.removeMonitor(monitor)
        self.monitor = nil
    }

    private func handle(_ event: NSEvent) {
        let hasModifiers = !event.modifierFlags.isDisjoint(with: [.control, .option, .shift, .command])
        switch Int(event.keyCode) {
        case kVK_Escape where !hasModifiers:
            isRecording = false
        case kVK_Delete where !hasModifiers, kVK_ForwardDelete where !hasModifiers:
            shortcut = nil
            isRecording = false
        default:
            if let recorded = GlobalShortcut(event: event) {
                shortcut = recorded
                isRecording = false
            } else {
                NSSound.beep()
            }
        }
    }
}
