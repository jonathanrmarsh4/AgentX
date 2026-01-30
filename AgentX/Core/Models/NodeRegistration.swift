//
//  NodeRegistration.swift
//  AgentX
//

import Foundation

struct NodeRegistration: Codable {
    let nodeId: String
    let name: String
    let platform: String
    var platformVersion: String?
    var appVersion: String?
    var capabilities: [String]?
    var pushToken: String?
    var pushProvider: String?
}

struct PairingRequest: Codable {
    let pairingCode: String
    let node: NodeRegistration
}

struct NodeTokenResponse: Codable {
    let nodeToken: String
    let expiresAt: String
    let refreshToken: String
    var websocketUrl: String?
}

struct RegisterResponse: Codable {
    var status: String?
    var nodeId: String?
}
