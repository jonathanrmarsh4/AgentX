//
//  ContentView.swift
//  AgentX
//
//  Root view: pairing or chat based on auth state. Handles cold-start from push.
//

import SwiftUI

struct ContentView: View {
    @StateObject private var authManager = AuthManager.shared
    @StateObject private var pushService = PushNotificationService.shared

    var body: some View {
        Group {
            if authManager.isAuthenticated {
                ChatView()
                    .onAppear {
                        if pushService.pendingRoute?.type == .message {
                            pushService.clearPendingRoute()
                        }
                    }
            } else {
                PairingView()
            }
        }
        .animation(.easeInOut, value: authManager.isAuthenticated)
    }
}

#Preview {
    ContentView()
}
