//
//  DebugInfoView.swift
//  AgentX
//

import SwiftUI
import CoreLocation

struct DebugInfoView: View {
    @StateObject private var push = PushNotificationService.shared
    @StateObject private var ws = WebSocketClient.shared
    @StateObject private var locationManager = LocationManager.shared

    var body: some View {
        Form {
            Section("Connection") {
                HStack {
                    Text("WebSocket")
                    Spacer()
                    Text(ws.isConnected ? "Connected" : "Disconnected")
                        .foregroundStyle(ws.isConnected ? .green : .secondary)
                }
            }
            Section("Push") {
                if let at = push.lastNotificationReceivedAt {
                    Text("Last received: \(at, style: .relative) ago")
                } else {
                    Text("Last received: never")
                }
                if let err = push.registrationError {
                    Text("Error: \(err)").foregroundStyle(.red)
                }
            }
            Section("Location") {
                HStack {
                    Text("Permission")
                    Spacer()
                    Text(statusString(locationManager.authorizationStatus))
                        .foregroundStyle(.secondary)
                }
                if let at = locationManager.lastLocationSentAt {
                    Text("Last update sent: \(at, style: .relative) ago")
                } else {
                    Text("Last update sent: never")
                }
                if let err = locationManager.lastError {
                    Text("Error: \(err)").foregroundStyle(.red)
                }
            }
        }
        .navigationTitle("Debug Info")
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
