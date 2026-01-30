//
//  APIClient.swift
//  AgentX
//
//  REST client for Clawdbot gateway (async/await, retry, Bearer auth).
//

import Foundation
import UIKit

enum APIError: LocalizedError {
    case invalidURL
    case noToken
    case httpStatus(Int, Data?)
    case decoding(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL: return "Invalid gateway URL"
        case .noToken: return "Not authenticated"
        case .httpStatus(let code, _): return "HTTP \(code)"
        case .decoding(let e): return "Decode error: \(e.localizedDescription)"
        }
    }
}

final class APIClient {
    static let shared = APIClient()
    private let session: URLSession
    private let keychain = KeychainService.shared

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        session = URLSession(configuration: config)
    }

    func baseURL(host: String, port: String) -> URL? {
        var components = URLComponents()
        components.scheme = "https"
        components.host = host
        components.port = Int(port)
        return components.url
    }

    func pair(gatewayHost: String, port: String, pairingCode: String, pushToken: String? = nil) async throws {
        guard let base = baseURL(host: gatewayHost, port: port) else {
            throw APIError.invalidURL
        }
        let nodeId = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
        let body = PairingRequest(
            pairingCode: pairingCode,
            node: NodeRegistration(
                nodeId: nodeId,
                name: UIDevice.current.name,
                platform: "ios",
                platformVersion: UIDevice.current.systemVersion,
                appVersion: "1.0.0",
                capabilities: ["location", "notifications", "microphone"],
                pushToken: pushToken,
                pushProvider: pushToken != nil ? "apns" : nil
            )
        )
        let url = base.appendingPathComponent("api/node/pair")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { return }
        if http.statusCode != 200 {
            throw APIError.httpStatus(http.statusCode, data)
        }
        let tokenResponse = try JSONDecoder().decode(NodeTokenResponse.self, from: data)
        let expiresAt = ISO8601DateFormatter().date(from: tokenResponse.expiresAt) ?? Date().addingTimeInterval(86400)
        await MainActor.run {
            AuthManager.shared.setCredentials(
                nodeToken: tokenResponse.nodeToken,
                refreshToken: tokenResponse.refreshToken,
                expiresAt: expiresAt
            )
        }
        // Store base URL for subsequent requests
        UserDefaults.standard.set(gatewayHost, forKey: "agentx.gatewayHost")
        UserDefaults.standard.set(port, forKey: "agentx.gatewayPort")
    }

    private static let maxRetries = 3
    private static let baseBackoff: UInt64 = 1_000_000_000 // 1 second in nanoseconds

    func request<T: Decodable>(
        path: String,
        method: String = "GET",
        body: (any Encodable)? = nil
    ) async throws -> T {
        var lastError: Error?
        for attempt in 0..<Self.maxRetries {
            do {
                return try await performRequest(path: path, method: method, body: body)
            } catch {
                lastError = error
                if attempt < Self.maxRetries - 1 {
                    let delay = Self.baseBackoff * (1 << attempt)
                    try? await Task.sleep(nanoseconds: delay)
                } else {
                    throw error
                }
            }
        }
        throw lastError ?? APIError.invalidURL
    }

    private func performRequest<T: Decodable>(
        path: String,
        method: String,
        body: (any Encodable)?
    ) async throws -> T {
        let host = UserDefaults.standard.string(forKey: "agentx.gatewayHost") ?? "localhost"
        let port = UserDefaults.standard.string(forKey: "agentx.gatewayPort") ?? "18789"
        guard let base = baseURL(host: host, port: port) else { throw APIError.invalidURL }
        guard let token = keychain.nodeToken else { throw APIError.noToken }

        let url = base.appendingPathComponent(path)
        var req = URLRequest(url: url)
        req.httpMethod = method
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        if let body = body {
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
            req.httpBody = try JSONEncoder().encode(body)
        }

        let (data, response) = try await session.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw APIError.httpStatus(0, data)
        }
        guard (200...299).contains(http.statusCode) else {
            throw APIError.httpStatus(http.statusCode, data)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    func requestVoid(path: String, method: String = "POST", body: (any Encodable)? = nil) async throws {
        let _: EmptyJSON = try await request(path: path, method: method, body: body)
    }

    func getMessages(limit: Int = 50, after: String? = nil, before: String? = nil) async throws -> MessagesResponse {
        var path = "api/node/messages?limit=\(limit)"
        if let a = after { path += "&after=\(a)" }
        if let b = before { path += "&before=\(b)" }
        return try await request(path: path, method: "GET")
    }

    func sendMessageREST(content: String, location: LocationPayload? = nil) async throws -> String? {
        struct SendBody: Encodable {
            let content: String
            let location: LocationPayload?
        }
        struct SendResponse: Decodable {
            let messageId: String?
        }
        let response: SendResponse = try await request(
            path: "api/node/messages",
            method: "POST",
            body: SendBody(content: content, location: location)
        )
        return response.messageId
    }

    func registerNode(pushToken: String) async throws {
        struct RegisterBody: Encodable {
            let nodeId: String
            let name: String
            let platform: String
            let pushToken: String
            let pushProvider: String
        }
        let nodeId = UIDevice.current.identifierForVendor?.uuidString ?? UUID().uuidString
        let body = RegisterBody(
            nodeId: nodeId,
            name: UIDevice.current.name,
            platform: "ios",
            pushToken: pushToken,
            pushProvider: "apns"
        )
        let _: RegisterResponse = try await request(path: "api/node/register", method: "POST", body: body)
    }

    func refreshToken(refreshToken: String) async throws -> NodeTokenResponse {
        let host = UserDefaults.standard.string(forKey: "agentx.gatewayHost") ?? "localhost"
        let port = UserDefaults.standard.string(forKey: "agentx.gatewayPort") ?? "18789"
        guard let base = baseURL(host: host, port: port) else { throw APIError.invalidURL }
        let url = base.appendingPathComponent("api/node/token/refresh")
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        struct RefreshBody: Encodable { let refreshToken: String }
        request.httpBody = try JSONEncoder().encode(RefreshBody(refreshToken: refreshToken))
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw APIError.httpStatus((response as? HTTPURLResponse)?.statusCode ?? 0, data)
        }
        return try JSONDecoder().decode(NodeTokenResponse.self, from: data)
    }
}

private struct EmptyJSON: Decodable {}
