//
//  AgentXApp.swift
//  AgentX
//
//  Native iOS client for Clawdbot (Moltbot) AI agents.
//

import SwiftUI

@main
struct AgentXApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .onChange(of: scenePhase) { newPhase in
            if newPhase == .active {
                Task { @MainActor in
                    await AuthManager.shared.refreshTokenIfNeeded()
                }
            }
        }
    }
}
