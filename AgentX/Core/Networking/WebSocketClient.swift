//
//  WebSocketClient.swift
//  AgentX
//
//  Foreground WebSocket connection with reconnection, ping/pong keepalives, and connection timeout.
//

import Foundation

struct WSMessagePayload {
    var id: String?
    var content: String?
    var role: MessageRole?
    var timestamp: Date?
}

final class WebSocketClient: ObservableObject {
    static let shared = WebSocketClient()
    @Published private(set) var isConnected = false
    private var task: URLSessionWebSocketTask?
    private var session: URLSession?
    private var receiveTask: Task<Void, Never>?
    private var reconnectTask: Task<Void, Never>?
    private var pingTask: Task<Void, Never>?
    private var watchdogTask: Task<Void, Never>?
    private var shouldBeConnected = false
    private var reconnectAttempt = 0
    private let maxReconnectAttempts = 5
    private let baseReconnectDelay: UInt64 = 1_000_000_000 // 1s in nanoseconds

    /// Ping interval (send ping every 30s).
    private let pingInterval: UInt64 = 30_000_000_000 // 30s in nanoseconds
    /// Consider connection dead if no message received in this many seconds.
    private let connectionTimeout: TimeInterval = 60
    /// How often the watchdog checks for timeout.
    private let watchdogInterval: UInt64 = 10_000_000_000 // 10s in nanoseconds

    private let lastReceivedLock = NSLock()
    private var _lastReceivedAt: Date = Date()
    private var lastReceivedAt: Date {
        get { lastReceivedLock.lock(); defer { lastReceivedLock.unlock() }; return _lastReceivedAt }
        set { lastReceivedLock.lock(); _lastReceivedAt = newValue; lastReceivedLock.unlock() }
    }

    var onMessageReceived: ((WSMessagePayload) -> Void)?
    var onTyping: ((Bool) -> Void)?
    var onConnectionChange: ((Bool) -> Void)?

    private var host: String { UserDefaults.standard.string(forKey: "agentx.gatewayHost") ?? "localhost" }
    private var port: String { UserDefaults.standard.string(forKey: "agentx.gatewayPort") ?? "18789" }

    private init() {}

    func connect() {
        shouldBeConnected = true
        performConnect()
    }

    func disconnect() {
        shouldBeConnected = false
        reconnectTask?.cancel()
        reconnectTask = nil
        pingTask?.cancel()
        pingTask = nil
        watchdogTask?.cancel()
        watchdogTask = nil
        receiveTask?.cancel()
        receiveTask = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        session?.invalidateAndCancel()
        session = nil
        reconnectAttempt = 0
        DispatchQueue.main.async { [weak self] in
            self?.isConnected = false
            self?.onConnectionChange?(false)
        }
    }

    private func performConnect() {
        guard shouldBeConnected, let token = KeychainService.shared.nodeToken else { return }
        guard let url = URL(string: "wss://\(host):\(port)/node/ws") else { return }
        var request = URLRequest(url: url)
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        let config = URLSessionConfiguration.default
        config.waitsForConnectivity = false
        let session = URLSession(configuration: config, delegate: nil, delegateQueue: nil)
        self.session = session
        let task = session.webSocketTask(with: request)
        self.task = task
        task.resume()
        lastReceivedAt = Date()
        DispatchQueue.main.async { [weak self] in
            self?.isConnected = true
            self?.onConnectionChange?(true)
        }
        receiveTask = Task { [weak self] in await self?.receiveLoop() }
        sendAuth(token: token)
        startPingTask()
        startWatchdogTask()
    }

    /// Exponential backoff: 1s, 2s, 4s, 8s, 16s (capped by maxReconnectAttempts).
    private func scheduleReconnect() {
        guard shouldBeConnected, reconnectAttempt < maxReconnectAttempts else { return }
        let delay = baseReconnectDelay * (1 << reconnectAttempt)
        reconnectAttempt += 1
        pingTask?.cancel()
        pingTask = nil
        watchdogTask?.cancel()
        watchdogTask = nil
        receiveTask?.cancel()
        receiveTask = nil
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        session?.invalidateAndCancel()
        session = nil
        DispatchQueue.main.async { [weak self] in
            self?.isConnected = false
            self?.onConnectionChange?(false)
        }
        reconnectTask = Task { [weak self] in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled else { return }
            await MainActor.run { self?.performConnect() }
        }
    }

    /// Send ping every 30s to keep connection alive and detect dead connections.
    private func startPingTask() {
        pingTask?.cancel()
        pingTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: self?.pingInterval ?? 30_000_000_000)
                guard !Task.isCancelled, self?.task != nil else { return }
                self?.sendJSON(["type": "ping", "timestamp": ISO8601DateFormatter().string(from: Date())])
            }
        }
    }

    /// If no message received within connectionTimeout, treat as dead and reconnect.
    private func startWatchdogTask() {
        watchdogTask?.cancel()
        watchdogTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: self?.watchdogInterval ?? 10_000_000_000)
                guard let self = self, !Task.isCancelled else { return }
                if Date().timeIntervalSince(self.lastReceivedAt) > self.connectionTimeout {
                    await MainActor.run { self.scheduleReconnect() }
                    return
                }
            }
        }
    }

    func sendMessage(content: String) {
        let payload: [String: Any] = [
            "type": "message",
            "id": UUID().uuidString,
            "payload": ["content": content]
        ]
        sendJSON(payload)
    }

    private func sendAuth(token: String) {
        let payload: [String: Any] = [
            "type": "auth",
            "payload": ["token": token]
        ]
        sendJSON(payload)
    }

    private func sendJSON(_ obj: [String: Any]) {
        guard let data = try? JSONSerialization.data(withJSONObject: obj),
              let task = task else { return }
        task.send(.data(data)) { _ in }
    }

    private func receiveLoop() async {
        guard let task = task else { return }
        do {
            let result = try await task.receive()
            lastReceivedAt = Date()
            switch result {
            case .string(let text):
                if let data = text.data(using: .utf8),
                   let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    handleMessage(json)
                }
            case .data(let data):
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    handleMessage(json)
                }
            @unknown default:
                break
            }
        } catch {
            DispatchQueue.main.async { [weak self] in
                self?.isConnected = false
                self?.onConnectionChange?(false)
            }
            scheduleReconnect()
            return
        }
        if !Task.isCancelled { await receiveLoop() }
    }

    private func handleMessage(_ json: [String: Any]) {
        let type = json["type"] as? String ?? ""
        let payload = json["payload"] as? [String: Any]
        let id = json["id"] as? String

        switch type {
        case "auth_ok":
            reconnectAttempt = 0
        case "auth_error":
            DispatchQueue.main.async { [weak self] in
                self?.isConnected = false
                self?.onConnectionChange?(false)
            }
        case "message":
            let content = payload?["content"] as? String
            let roleRaw = payload?["role"] as? String
            let role = MessageRole(rawValue: roleRaw ?? "") ?? .assistant
            let tsStr = payload?["timestamp"] as? String
            let timestamp = tsStr.flatMap { ISO8601DateFormatter().date(from: $0) } ?? Date()
            DispatchQueue.main.async { [weak self] in
                self?.onMessageReceived?(WSMessagePayload(id: id, content: content, role: role, timestamp: timestamp))
            }
        case "typing":
            let typing = (payload?["isTyping"] as? Bool) ?? false
            DispatchQueue.main.async { [weak self] in self?.onTyping?(typing) }
        case "ping":
            sendJSON(["type": "pong", "timestamp": ISO8601DateFormatter().string(from: Date())])
        case "pong":
            break
        default:
            break
        }
    }
}
