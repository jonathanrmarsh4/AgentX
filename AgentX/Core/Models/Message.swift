//
//  Message.swift
//  AgentX
//

import Foundation

enum MessageRole: String, Codable {
    case user
    case assistant
    case system
}

struct ChatMessage: Codable, Identifiable, Equatable {
    let id: String
    let content: String
    let role: MessageRole
    let timestamp: Date
    var attachments: [Attachment]?

    enum CodingKeys: String, CodingKey { case id, content, role, timestamp, attachments }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(String.self, forKey: .id)
        content = try c.decode(String.self, forKey: .content)
        role = try c.decode(MessageRole.self, forKey: .role)
        let tsStr = try c.decode(String.self, forKey: .timestamp)
        timestamp = ISO8601DateFormatter().date(from: tsStr) ?? Date()
        attachments = try c.decodeIfPresent([Attachment].self, forKey: .attachments)
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(content, forKey: .content)
        try c.encode(role, forKey: .role)
        try c.encode(ISO8601DateFormatter().string(from: timestamp), forKey: .timestamp)
        try c.encodeIfPresent(attachments, forKey: .attachments)
    }

    init(id: String, content: String, role: MessageRole, timestamp: Date, attachments: [Attachment]?) {
        self.id = id
        self.content = content
        self.role = role
        self.timestamp = timestamp
        self.attachments = attachments
    }

    static func == (lhs: ChatMessage, rhs: ChatMessage) -> Bool { lhs.id == rhs.id }
}

struct Attachment: Codable {
    let type: String
    var url: String?
    var mimeType: String?
    var size: Int?
    var filename: String?
}

struct MessagesResponse: Codable {
    let messages: [ChatMessage]
    var hasMore: Bool?
}
