//
//  SettingsView.swift
//  AgentX
//

import SwiftUI

struct SettingsView: View {
    @StateObject private var authManager = AuthManager.shared

    var body: some View {
        Form {
            Section("Connection") {
                HStack {
                    Text("Status")
                    Spacer()
                    Text(authManager.isAuthenticated ? "Connected" : "Disconnected")
                        .foregroundStyle(authManager.isAuthenticated ? .green : .secondary)
                }
                Button("Sign Out", role: .destructive) {
                    AuthManager.shared.clearCredentials()
                }
            }
            Section("Location") {
                NavigationLink("Location", destination: LocationSettingsView())
            }
            Section("Debug") {
                NavigationLink("Debug Info", destination: DebugInfoView())
            }
        }
        .navigationTitle("Settings")
    }
}

#Preview {
    NavigationStack {
        SettingsView()
    }
}
