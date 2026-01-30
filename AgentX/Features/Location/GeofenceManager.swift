//
//  GeofenceManager.swift
//  AgentX
//
//  Fetches geofences from gateway and monitors enter/exit (max 20 on iOS).
//

import Foundation
import CoreLocation

@MainActor
final class GeofenceManager: ObservableObject {
    static let shared = GeofenceManager()
    @Published private(set) var geofences: [Geofence] = []
    @Published private(set) var lastFetchAt: Date?

    private let locationManager = CLLocationManager()
    private var monitoredRegions: [String: CLCircularRegion] = [:]
    private let maxGeofences = 20

    private init() {
        locationManager.delegate = GeofenceManagerDelegate.shared
    }

    func fetchGeofences() async {
        do {
            let response: GeofencesResponse = try await APIClient.shared.request(path: "api/node/geofences", method: "GET")
            geofences = Array(response.geofences.prefix(maxGeofences))
            lastFetchAt = Date()
            registerGeofences(geofences)
        } catch { /* non-fatal */ }
    }

    private func registerGeofences(_ list: [Geofence]) {
        for region in locationManager.monitoredRegions {
            locationManager.stopMonitoring(for: region)
        }
        monitoredRegions.removeAll()
        for gf in list where (gf.enabled ?? true) {
            let center = CLLocationCoordinate2D(latitude: gf.latitude, longitude: gf.longitude)
            let region = CLCircularRegion(center: center, radius: gf.radius, identifier: gf.id)
            region.notifyOnEntry = (gf.triggers ?? ["enter", "exit"]).contains("enter")
            region.notifyOnExit = (gf.triggers ?? ["enter", "exit"]).contains("exit")
            locationManager.startMonitoring(for: region)
            monitoredRegions[gf.id] = region
        }
    }

    func reportGeofenceEvent(geofenceId: String, trigger: String, location: CLLocation?) async {
        let timestamp = ISO8601DateFormatter().string(from: location?.timestamp ?? Date())
        let payload = GeofenceEvent(
            geofenceId: geofenceId,
            trigger: trigger,
            location: location.map { LocationPayload(from: $0) },
            timestamp: timestamp
        )
        do {
            try await APIClient.shared.requestVoid(path: "api/node/geofence/event", method: "POST", body: payload)
        } catch { /* non-fatal */ }
    }
}

private final class GeofenceManagerDelegate: NSObject, CLLocationManagerDelegate {
    static let shared = GeofenceManagerDelegate()
    private override init() { super.init() }
    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        guard let circular = region as? CLCircularRegion else { return }
        Task { @MainActor in
            let location = manager.location
            await GeofenceManager.shared.reportGeofenceEvent(geofenceId: circular.identifier, trigger: "enter", location: location)
        }
    }
    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        guard let circular = region as? CLCircularRegion else { return }
        Task { @MainActor in
            let location = manager.location
            await GeofenceManager.shared.reportGeofenceEvent(geofenceId: circular.identifier, trigger: "exit", location: location)
        }
    }
}
