//
//  Geofence.swift
//  AgentX
//
//  Geofence models aligned to OpenAPI spec.
//

import Foundation

struct Geofence: Codable, Identifiable {
    let id: String
    var name: String?
    let latitude: Double
    let longitude: Double
    let radius: Double
    var triggers: [String]?
    var dwellTime: Int?
    var enabled: Bool?
}

struct GeofencesResponse: Codable {
    let geofences: [Geofence]
}

struct GeofenceEvent: Codable {
    let geofenceId: String
    let trigger: String
    var location: LocationPayload?
    let timestamp: String
}
