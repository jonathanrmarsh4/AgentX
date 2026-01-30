//
//  PushNotificationService.swift
//  AgentX
//
//  APNs registration and notification handling.
//

import Foundation
import UserNotifications

enum PushNotificationType: String {
    case message
    case alert
    case location_request
    case action
    case unknown
}

struct PushNotificationData {
    let type: PushNotificationType
    let sessionKey: String?
    let messageId: String?
    let actionUrl: String?
}

@MainActor
final class PushNotificationService: ObservableObject {
    static let shared = PushNotificationService()

    @Published private(set) var lastNotificationReceivedAt: Date?
    @Published private(set) var lastNotificationPayload: [String: Any]?
    @Published private(set) var registrationError: String?
    @Published private(set) var deviceToken: String?
    @Published var pendingRoute: PendingRoute?

    struct PendingRoute {
        let type: PushNotificationType
        let messageId: String?
    }

    private init() {}

    func didRegisterForRemoteNotifications(deviceToken: String) {
        registrationError = nil
        self.deviceToken = deviceToken
        AuthManager.shared.updatePushToken(deviceToken)
        Task { await registerPushTokenWithGateway(deviceToken) }
    }

    private func registerPushTokenWithGateway(_ token: String) async {
        guard AuthManager.shared.isAuthenticated else { return }
        do {
            try await APIClient.shared.registerNode(pushToken: token)
        } catch { /* non-fatal */ }
    }

    func didFailToRegister(error: Error) {
        registrationError = error.localizedDescription
    }

    func handleRemoteNotification(userInfo: [AnyHashable: Any]) {
        lastNotificationReceivedAt = Date()
        lastNotificationPayload = userInfo as? [String: Any]
        let data = parsePayload(userInfo)
        switch data.type {
        case .message:
            pendingRoute = PendingRoute(type: .message, messageId: data.messageId)
        case .alert:
            pendingRoute = PendingRoute(type: .alert, messageId: data.messageId)
        case .location_request:
            pendingRoute = PendingRoute(type: .location_request, messageId: nil)
            LocationManager.shared.submitLocationIfAuthorized()
        default:
            break
        }
    }

    func clearPendingRoute() {
        pendingRoute = nil
    }

    private func parsePayload(_ userInfo: [AnyHashable: Any]) -> PushNotificationData {
        guard let data = userInfo["data"] as? [String: Any] else {
            return PushNotificationData(type: .unknown, sessionKey: nil, messageId: nil, actionUrl: nil)
        }
        let typeRaw = data["type"] as? String ?? ""
        let type = PushNotificationType(rawValue: typeRaw) ?? .unknown
        return PushNotificationData(
            type: type,
            sessionKey: data["sessionKey"] as? String,
            messageId: data["messageId"] as? String,
            actionUrl: data["actionUrl"] as? String
        )
    }

    func requestAuthorization() async -> Bool {
        do {
            let granted = try await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
            return granted
        } catch {
            registrationError = error.localizedDescription
            return false
        }
    }
}
