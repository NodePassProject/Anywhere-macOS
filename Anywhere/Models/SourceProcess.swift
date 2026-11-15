//
//  SourceProcess.swift
//  Anywhere
//
//  Created by NodePassProject on 11/15/26.
//

import Foundation
import AnywhereCore

nonisolated struct SourceProcess: Equatable, Sendable {
    let pid: Int32
    let executablePath: String
    let name: String
    let representedPath: String

    init(_ process: TunnelRequestProcess) {
        pid = process.pid
        executablePath = process.path
        name = process.applicationName ?? process.executableName
        representedPath = process.applicationPath ?? process.path
    }
}
