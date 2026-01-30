//
//  ChatViewModel.swift
//  AgentX
//

import Foundation
import Combine

@MainActor
final class ChatViewModel: ObservableObject {
    @Published var messages: [ChatMessage] = []
    @Published var isTyping = false
    @Published var connectionState: ConnectionState = .disconnected

    private let webSocket = WebSocketClient.shared
    private let messageStore = MessageStore.shared
    private let offlineQueue = OfflineMessageQueue.shared

    enum ConnectionState {
        case disconnected
        case connecting
        case connected
    }

    init() {
        messages = messageStore.messages()
    }

    func connectIfNeeded() {
        webSocket.connect()
        webSocket.onMessageReceived = { [weak self] msg in self?.handleWSMessage(msg) }
        webSocket.onTyping = { [weak self] typing in self?.isTyping = typing }
        webSocket.onConnectionChange = { [weak self] connected in
            self?.connectionState = connected ? .connected : .disconnected
            if connected {
                self?.syncHistoryAndFlushQueue()
            }
        }
        connectionState = .connecting
        Task { await syncHistoryAndFlushQueue() }
    }

    func disconnect() {
        webSocket.disconnect()
        connectionState = .disconnected
    }

    func sendMessage(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        let clientId = UUID().uuidString
        let userMessage = ChatMessage(
            id: clientId,
            content: trimmed,
            role: .user,
            timestamp: Date(),
            attachments: nil
        )
        messageStore.append(userMessage)
        messages = messageStore.messages()

        if connectionState == .connected {
            webSocket.sendMessage(content: trimmed)
        } else {
            offlineQueue.enqueue(content: trimmed)
            Task { await flushOfflineQueueViaREST() }
        }
    }

    private func handleWSMessage(_ msg: WSMessagePayload) {
        let chatMsg = ChatMessage(
            id: msg.id ?? UUID().uuidString,
            content: msg.content ?? "",
            role: msg.role ?? .assistant,
            timestamp: msg.timestamp ?? Date(),
            attachments: nil
        )
        messageStore.append(chatMsg)
        messages = messageStore.messages()
    }

    private func syncHistoryAndFlushQueue() {
        Task {
            await fetchHistory()
            await flushOfflineQueueViaREST()
        }
    }

    private func fetchHistory() async {
        do {
            let lastId = messages.last?.id
            let response = try await APIClient.shared.getMessages(limit: 50, after: lastId)
            messageStore.append(contentsOf: response.messages)
            messages = messageStore.messages()
        } catch { /* non-fatal */ }
    }

    private func flushOfflineQueueViaREST() async {
        let pending = offlineQueue.dequeueAll()
        for msg in pending {
            do {
                _ = try await APIClient.shared.sendMessageREST(content: msg.content)
            } catch {
                offlineQueue.enqueue(content: msg.content)
            }
        }
    }
}
