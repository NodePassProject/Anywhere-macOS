//
//  main.swift
//  Anywhere
//
//  Created by NodePassProject on 11/9/26.
//

import Foundation
import NetworkExtension
import AnywhereCore

var fileLimit = rlimit()
if getrlimit(RLIMIT_NOFILE, &fileLimit) == 0 {
    let wanted = min(rlim_t(OPEN_MAX), fileLimit.rlim_max)
    if fileLimit.rlim_cur < wanted {
        fileLimit.rlim_cur = wanted
        setrlimit(RLIMIT_NOFILE, &fileLimit)
    }
}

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
