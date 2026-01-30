//
//  LocationSettingsView.swift
//  AgentX
//

import SwiftUI
import CoreLocation

struct LocationSettingsView: View {
    @StateObject private var locationManager = LocationManager.shared
    @StateObject private var geofenceManager = GeofenceManager.shared

    var body: some View {
        Form {
            Section("Permission") {
                HStack {
                    Text("Status")
                    Spacer()
                    Text(statusString(locationManager.authorizationStatus))
                        .foregroundStyle(.secondary)
                }
                if locationManager.authorizationStatus == .notDetermined {
                    Button("Request When In Use") {
                        locationManager.requestWhenInUseAuthorization()
                    }
                    Button("Request Always") {
                        locationManager.requestAlwaysAuthorization()
                    }
                }
            }
            Section("Updates") {
                if let at = locationManager.lastLocationSentAt {
                    Text("Last sent: \(at, style: .relative) ago")
                } else {
                    Text("Last sent: never")
                }
                if let err = locationManager.lastError {
                    Text("Error: \(err)").foregroundStyle(.red)
                }
                Button("Send location now") {
                    locationManager.submitLocationIfAuthorized()
                }
            }
            Section("Geofences") {
                if let at = geofenceManager.lastFetchAt {
                    Text("Fetched: \(at, style: .relative) ago")
                }
                Text("Monitoring \(geofenceManager.geofences.count) zones")
                Button("Refresh geofences") {
                    Task { await geofenceManager.fetchGeofences() }
                }
            }
        }
        .navigationTitle("Location")
        .onAppear {
            Task { await geofenceManager.fetchGeofences() }
        }
    }

    private func statusString(_ status: CLAuthorizationStatus) -> String {
        switch status {
        case .notDetermined: return "Not determined"
        case .restricted: return "Restricted"
        case .denied: return "Denied"
        case .authorizedAlways: return "Always"
        case .authorizedWhenInUse: return "When in use"
        @unknown default: return "Unknown"
        }
    }
}

#Preview {
    NavigationStack {
        LocationSettingsView()
    }
}
