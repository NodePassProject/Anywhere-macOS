//
//  SleepAssertion.swift
//  Anywhere
//
//  Created by NodePassProject on 11/19/26.
//

import Foundation
import IOKit.pwr_mgt
import Synchronization
import AnywhereCore

nonisolated private let logger = AnywhereLogger(category: "SleepAssertion")

nonisolated final class SleepAssertion: Sendable {
    private static let reason = "Anywhere is routing for other devices on the local network"

    private let assertion = Mutex<IOPMAssertionID?>(nil)

    func set(_ enabled: Bool) {
        assertion.withLock { held in
            if enabled {
                guard held == nil else { return }
                var id = IOPMAssertionID(kIOPMNullAssertionID)
                let status = IOPMAssertionCreateWithName(
                    kIOPMAssertionTypePreventUserIdleSystemSleep as CFString,
                    IOPMAssertionLevel(kIOPMAssertionLevelOn),
                    Self.reason as CFString,
                    &id
                )
                guard status == kIOReturnSuccess else {
                    logger.error(.gateway, "Sleep assertion could not be created: \(status)")
                    return
                }
                held = id
                logger.info(.gateway, "Preventing idle sleep")
            } else {
                guard let id = held else { return }
                held = nil
                let status = IOPMAssertionRelease(id)
                if status != kIOReturnSuccess {
                    logger.error(.gateway, "Sleep assertion could not be released: \(status)")
                }
                logger.info(.gateway, "Allowing idle sleep")
            }
        }
    }
}
