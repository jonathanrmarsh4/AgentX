//
//  Location.swift
//  AgentX
//
//  Location model aligned to OpenAPI spec.
//

import Foundation
import CoreLocation

struct LocationPayload: Codable {
    let latitude: Double
    let longitude: Double
    var altitude: Double?
    var accuracy: Double?
    var altitudeAccuracy: Double?
    var heading: Double?
    var speed: Double?
    let timestamp: String
    var source: String?

    enum CodingKeys: String, CodingKey {
        case latitude, longitude, altitude, accuracy, altitudeAccuracy, heading, speed, timestamp, source
    }

    init(latitude: Double, longitude: Double, altitude: Double? = nil, accuracy: Double? = nil,
         altitudeAccuracy: Double? = nil, heading: Double? = nil, speed: Double? = nil,
         timestamp: String, source: String? = nil) {
        self.latitude = latitude
        self.longitude = longitude
        self.altitude = altitude
        self.accuracy = accuracy
        self.altitudeAccuracy = altitudeAccuracy
        self.heading = heading
        self.speed = speed
        self.timestamp = timestamp
        self.source = source
    }

    init(from location: CLLocation) {
        latitude = location.coordinate.latitude
        longitude = location.coordinate.longitude
        altitude = location.altitude != 0 ? location.altitude : nil
        accuracy = location.horizontalAccuracy >= 0 ? location.horizontalAccuracy : nil
        altitudeAccuracy = location.verticalAccuracy >= 0 ? location.verticalAccuracy : nil
        heading = location.course >= 0 ? location.course : nil
        speed = location.speed >= 0 ? location.speed : nil
        timestamp = ISO8601DateFormatter().string(from: location.timestamp)
        source = "fused"
    }
}

struct LocationUpdateRequest: Codable {
    let location: LocationPayload
    var batteryLevel: Double?
    var batteryState: String?
    var activity: String?
}
