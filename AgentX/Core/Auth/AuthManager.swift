//
//  AuthManager.swift
//  AgentX
//
//  Token lifecycle and authentication state.
//

import Foundation

@MainActor
final class AuthManager: ObservableObject {
    static let shared = AuthManager()

    @Published private(set) var isAuthenticated: Bool = false

    private let keychain = KeychainService.shared
    private var pushToken: String?

    private init() {
        isAuthenticated = keychain.nodeToken != nil
    }

    func updatePushToken(_ token: String) {
        pushToken = token
    }

    func setCredentials(nodeToken: String, refreshToken: String, expiresAt: Date) {
        keychain.save(nodeToken: nodeToken, refreshToken: refreshToken, expiresAt: expiresAt)
        isAuthenticated = true
    }

    func clearCredentials() {
        keychain.clear()
        pushToken = nil
        isAuthenticated = false
    }

    var nodeToken: String? { keychain.nodeToken }
    var refreshToken: String? { keychain.refreshToken }
    var expiresAt: Date? { keychain.expiresAt }

    /// Call on app foreground to refresh token if near expiry (e.g. 5 min before).
    func refreshTokenIfNeeded() async {
        guard let expiresAt = keychain.expiresAt,
              let refresh = keychain.refreshToken else { return }
        let buffer: TimeInterval = 5 * 60
        guard Date().addingTimeInterval(buffer) >= expiresAt else { return }
        do {
            let response = try await APIClient.shared.refreshToken(refreshToken: refresh)
            let newExpires = ISO8601DateFormatter().date(from: response.expiresAt) ?? Date().addingTimeInterval(86400)
            setCredentials(
                nodeToken: response.nodeToken,
                refreshToken: response.refreshToken,
                expiresAt: newExpires
            )
        } catch {
            if (error as NSError).code == 401 { clearCredentials() }
        }
    }
}
