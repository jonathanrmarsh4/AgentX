//
//  WebSocketMessage.swift
//  AgentX
//
//  WebSocket envelope and message types from API spec.
//

import Foundation

enum WebSocketMessageType: String, Codable {
    case auth
    case auth_ok
    case auth_error
    case ping
    case pong
    case message
    case message_ack
    case typing
    case location
    case geofence
    case notification
    case error
}

struct WebSocketEnvelope<T: Codable>: Codable {
    let type: WebSocketMessageType
    var payload: T?
    var id: String?
    var timestamp: String?
}

struct WSAuthPayload: Codable {
    let token: String
}

struct WSMessagePayloadCodable: Codable {
    var content: String?
    var role: String?
    var timestamp: String?
}

struct WSTypingPayload: Codable {
    let isTyping: Bool
}

struct WSLocationRequestPayload: Codable {
    let action: String
    var accuracy: String?
    var reason: String?
}

struct WSLocationUpdatePayload: Codable {
    let action: String
    var location: LocationPayload?
}
