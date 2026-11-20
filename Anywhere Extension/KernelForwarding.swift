//
//  KernelForwarding.swift
//  Anywhere
//
//  Created by NodePassProject on 11/19/26.
//

import Foundation
import Synchronization
import AnywhereCore

nonisolated private let logger = AnywhereLogger(category: "KernelForwarding")

nonisolated final class KernelForwarding: Sendable {
    private static let name = "net.inet.ip.forwarding"

    private let marker: URL
    private let lock = Mutex(())

    init(directory: URL) {
        marker = directory.appendingPathComponent("gateway-forwarding")
    }

    func set(_ enabled: Bool) {
        lock.withLock { _ in
            if enabled {
                enable()
            } else {
                restore()
            }
        }
    }

    private func enable() {
        guard let current = Self.read() else {
            logger.error(.gateway, "Reading \(Self.name) failed: \(Self.lastError())")
            return
        }
        guard current == 0 else { return }
        guard FileManager.default.createFile(atPath: marker.path, contents: nil) else {
            logger.error(.gateway, "Forwarding marker could not be written; leaving \(Self.name) off")
            return
        }
        guard Self.write(1) else {
            logger.error(.gateway, "Enabling \(Self.name) failed: \(Self.lastError())")
            try? FileManager.default.removeItem(at: marker)
            return
        }
        logger.info(.gateway, "Kernel IP forwarding enabled")
    }

    private func restore() {
        guard FileManager.default.fileExists(atPath: marker.path) else { return }
        guard Self.write(0) else {
            logger.error(.gateway, "Disabling \(Self.name) failed: \(Self.lastError())")
            return
        }
        try? FileManager.default.removeItem(at: marker)
        logger.info(.gateway, "Kernel IP forwarding disabled")
    }

    private static func read() -> Int32? {
        var value: Int32 = 0
        var size = MemoryLayout<Int32>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0 else { return nil }
        return value
    }

    private static func write(_ value: Int32) -> Bool {
        var value = value
        return sysctlbyname(name, nil, nil, &value, MemoryLayout<Int32>.size) == 0
    }

    private static func lastError() -> String {
        String(cString: strerror(errno))
    }
}
