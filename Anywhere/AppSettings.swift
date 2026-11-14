//
//  AppSettings.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import Foundation
import Observation
import AnywhereCore

@Observable
final class AppSettings {
    var theme: Theme {
        didSet {
            guard theme != oldValue else { return }
            theme.store()
        }
    }

    var proxyMode: ProxyMode {
        didSet {
            guard proxyMode != oldValue, proxyMode != AWCore.getProxyMode() else { return }
            AWCore.setProxyMode(proxyMode)
            AWNotificationCenter.post(.tunnelSettings)
        }
    }

    var isGlobalMode: Bool {
        get { proxyMode == .global }
        set { proxyMode = newValue ? .global : .rule }
    }

    @ObservationIgnored private var tunnelSettingsObserver: Task<Void, Never>?

    init() {
        theme = Theme.load()
        proxyMode = AWCore.getProxyMode()
        tunnelSettingsObserver = Task { [weak self] in
            for await _ in AWNotificationCenter.observe([.tunnelSettings]) {
                guard let self else { return }
                self.proxyMode = AWCore.getProxyMode()
            }
        }
    }

    deinit {
        tunnelSettingsObserver?.cancel()
    }
}
