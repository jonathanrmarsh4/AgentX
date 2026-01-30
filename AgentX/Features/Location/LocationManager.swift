//
//  LocationManager.swift
//  AgentX
//
//  Battery-efficient location updates and submission to gateway.
//

import Foundation
import CoreLocation
import UIKit

@MainActor
final class LocationManager: NSObject, ObservableObject {
    static let shared = LocationManager()
    @Published private(set) var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published private(set) var lastLocationSentAt: Date?
    @Published private(set) var lastError: String?

    private let manager = CLLocationManager()

    override private init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        authorizationStatus = manager.authorizationStatus
        UIDevice.current.isBatteryMonitoringEnabled = true
    }

    func requestWhenInUseAuthorization() {
        manager.requestWhenInUseAuthorization()
    }

    func requestAlwaysAuthorization() {
        manager.requestAlwaysAuthorization()
    }

    func submitLocationIfAuthorized() {
        guard authorizationStatus == .authorizedAlways || authorizationStatus == .authorizedWhenInUse else { return }
        manager.requestLocation()
    }

    func startSignificantLocationChanges() {
        manager.startMonitoringSignificantLocationChanges()
    }

    func stopSignificantLocationChanges() {
        manager.stopMonitoringSignificantLocationChanges()
    }
}

extension LocationManager: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            authorizationStatus = manager.authorizationStatus
            if manager.authorizationStatus == .authorizedAlways || manager.authorizationStatus == .authorizedWhenInUse {
                startSignificantLocationChanges()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            await submitLocation(location)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            lastError = error.localizedDescription
        }
    }

    private func submitLocation(_ location: CLLocation) async {
        let payload = LocationPayload(from: location)
        let batteryLevel = Double(UIDevice.current.batteryLevel)
        let batteryState: String
        switch UIDevice.current.batteryState {
        case .charging, .full: batteryState = "charging"
        case .unplugged: batteryState = "unplugged"
        default: batteryState = "unknown"
        }
        let body = LocationUpdateRequest(
            location: payload,
            batteryLevel: batteryLevel >= 0 ? batteryLevel : nil,
            batteryState: batteryState,
            activity: "unknown"
        )
        do {
            try await APIClient.shared.requestVoid(path: "api/node/location", method: "POST", body: body)
            lastLocationSentAt = Date()
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }
}
