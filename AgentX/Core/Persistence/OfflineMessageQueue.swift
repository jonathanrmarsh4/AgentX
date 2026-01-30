//
//  OfflineMessageQueue.swift
//  AgentX
//
//  Queue outbound messages when disconnected; flush on reconnect or via REST.
//

import Foundation

struct QueuedMessage: Codable, Equatable {
    let clientMessageId: String
    let content: String
    let createdAt: Date
}

final class OfflineMessageQueue {
    static let shared = OfflineMessageQueue()
    private let key = "agentx.offlineMessageQueue"
    private let queue = DispatchQueue(label: "agentx.offlinequeue")

    private init() {}

    func enqueue(content: String) {
        let msg = QueuedMessage(
            clientMessageId: UUID().uuidString,
            content: content,
            createdAt: Date()
        )
        queue.async { [weak self] in
            guard let self = self else { return }
            var list = self.load()
            list.append(msg)
            self.save(list)
        }
    }

    func dequeueAll() -> [QueuedMessage] {
        queue.sync {
            let list = load()
            save([])
            return list
        }
    }

    func peek() -> [QueuedMessage] {
        queue.sync { load() }
    }

    private func load() -> [QueuedMessage] {
        guard let data = UserDefaults.standard.data(forKey: key),
              let list = try? JSONDecoder().decode([QueuedMessage].self, from: data) else {
            return []
        }
        return list
    }

    private func save(_ list: [QueuedMessage]) {
        if let data = try? JSONEncoder().encode(list) {
            UserDefaults.standard.set(data, forKey: key)
        }
    }
}
