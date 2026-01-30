//
//  AgentProvider.swift
//  AgentX
//
//  Protocol for agent abstraction; allows future agents beyond Clawdbot.
//

import Foundation

protocol AgentProvider {
    var displayName: String { get }
    func connect()
    func disconnect()
    func sendMessage(content: String)
}
