//
//  ClawdbotProvider.swift
//  AgentX
//
//  Clawdbot gateway implementation of AgentProvider.
//

import Foundation

final class ClawdbotProvider: AgentProvider {
    static let shared = ClawdbotProvider()
    var displayName: String { "Clawdbot" }

    private let webSocket = WebSocketClient.shared
    private let apiClient = APIClient.shared

    private init() {}

    func connect() {
        webSocket.connect()
    }

    func disconnect() {
        webSocket.disconnect()
    }

    func sendMessage(content: String) {
        webSocket.sendMessage(content: content)
    }
}
