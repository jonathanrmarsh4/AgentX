//
//  MessageStore.swift
//  AgentX
//
//  Local persistence of message history (file-based for iOS 16 compatibility).
//

import Foundation

final class MessageStore {
    static let shared = MessageStore()
    private let fileManager = FileManager.default
    private let queue = DispatchQueue(label: "agentx.messagestore")
    private var cache: [ChatMessage] = []
    private let limit = 500

    private var fileURL: URL? {
        fileManager.urls(for: .documentDirectory, in: .userDomainMask).first?
            .appendingPathComponent("messages.json")
    }

    private init() {
        load()
    }

    func messages() -> [ChatMessage] {
        queue.sync { cache.sorted { ($0.timestamp) < ($1.timestamp) } }
    }

    func append(_ message: ChatMessage) {
        queue.async { [weak self] in
            guard let self = self else { return }
            if !self.cache.contains(where: { $0.id == message.id }) {
                self.cache.append(message)
                self.trimAndSave()
            }
        }
    }

    func append(contentsOf messages: [ChatMessage]) {
        queue.async { [weak self] in
            guard let self = self else { return }
            for msg in messages {
                if !self.cache.contains(where: { $0.id == msg.id }) {
                    self.cache.append(msg)
                }
            }
            self.trimAndSave()
        }
    }

    func replaceAll(with messages: [ChatMessage]) {
        queue.async { [weak self] in
            self?.cache = messages
            self?.trimAndSave()
        }
    }

    private func trimAndSave() {
        cache.sort { $0.timestamp < $1.timestamp }
        if cache.count > limit {
            cache = Array(cache.suffix(limit))
        }
        save()
    }

    private func load() {
        guard let url = fileURL,
              fileManager.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let str = try container.decode(String.self)
            return ISO8601DateFormatter().date(from: str) ?? Date()
        }
        if let loaded = try? decoder.decode([ChatMessage].self, from: data) {
            cache = loaded
        }
    }

    private func save() {
        guard let url = fileURL else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(ISO8601DateFormatter().string(from: date))
        }
        guard let data = try? encoder.encode(cache) else { return }
        try? data.write(to: url)
    }
}
