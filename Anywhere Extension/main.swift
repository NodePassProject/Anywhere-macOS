//
//  main.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import Foundation
import NetworkExtension
import AnywhereCore

let container = AWCore.Environment.appGroupContainer
AWCore.bootstrap(
    AWCore.Environment(
        settings: PropertyListStore(url: container.appendingPathComponent("settings.plist")),
        dataDirectory: container,
        changes: .inProcess,
        certificateStorage: SnapshotCertificateStorage()
    )
)

autoreleasepool {
    NEProvider.startSystemExtensionMode()
}

dispatchMain()
