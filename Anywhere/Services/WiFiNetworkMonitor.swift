//
//  WiFiNetworkMonitor.swift
//  Anywhere
//
//  Created by NodePassProject on 11/13/26.
//

import Foundation
import CoreLocation
import CoreWLAN
import Observation
import AnywhereCore

nonisolated private let logger = AnywhereLogger(category: "WiFiNetworkMonitor")

@Observable
final class WiFiNetworkMonitor: NSObject {
    private(set) var authorizationStatus: CLAuthorizationStatus

    @ObservationIgnored var onChange: (() -> Void)?

    @ObservationIgnored private let locationManager: CLLocationManager
    @ObservationIgnored private let wifiClient = CWWiFiClient.shared()

    override init() {
        let locationManager = CLLocationManager()
        self.locationManager = locationManager
        self.authorizationStatus = locationManager.authorizationStatus
        super.init()
        locationManager.delegate = self
        wifiClient.delegate = self
        do {
            try wifiClient.startMonitoringEvent(with: .ssidDidChange)
            try wifiClient.startMonitoringEvent(with: .linkDidChange)
        } catch {
            logger.report(.wifi, "Event monitoring failed", error: error)
        }
    }

    var currentSSID: String? {
        wifiClient.interface()?.ssid()
    }

    var isAccessGranted: Bool {
        authorizationStatus == .authorizedAlways
    }

    var isAccessDenied: Bool {
        authorizationStatus == .denied || authorizationStatus == .restricted
    }

    func requestAccess() {
        locationManager.requestWhenInUseAuthorization()
    }
}

extension WiFiNetworkMonitor: @MainActor CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        onChange?()
    }
}

extension WiFiNetworkMonitor: CWEventDelegate {
    nonisolated func ssidDidChangeForWiFiInterface(withName interfaceName: String) {
        Task { @MainActor in onChange?() }
    }

    nonisolated func linkDidChangeForWiFiInterface(withName interfaceName: String) {
        Task { @MainActor in onChange?() }
    }
}
