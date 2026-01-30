//
//  KeychainService.swift
//  AgentX
//
//  Secure storage for nodeToken and refreshToken.
//

import Foundation
import Security

final class KeychainService {
    static let shared = KeychainService()
    private let serviceName = "com.agentx.tokens"

    private init() {}

    private func key(_ name: String) -> String { "\(serviceName).\(name)" }

    var nodeToken: String? { getString(key("nodeToken")) }
    var refreshToken: String? { getString(key("refreshToken")) }
    var expiresAt: Date? {
        guard let raw = getString(key("expiresAt")) else { return nil }
        return ISO8601DateFormatter().date(from: raw)
    }

    func save(nodeToken: String, refreshToken: String, expiresAt: Date) {
        set(key("nodeToken"), value: nodeToken)
        set(key("refreshToken"), value: refreshToken)
        let formatter = ISO8601DateFormatter()
        set(key("expiresAt"), value: formatter.string(from: expiresAt))
    }

    func clear() {
        delete(key("nodeToken"))
        delete(key("refreshToken"))
        delete(key("expiresAt"))
    }

    private func set(_ key: String, value: String) {
        delete(key)
        guard let data = value.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: key,
            kSecValueData as String: data
        ]
        SecItemAdd(query as CFDictionary, nil)
    }

    private func getString(_ key: String) -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private func delete(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: serviceName,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }
}
