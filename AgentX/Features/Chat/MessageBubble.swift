//
//  MessageBubble.swift
//  AgentX
//

import SwiftUI

struct MessageBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 48) }
            Text(message.content)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(message.role == .user ? Color.blue : Color.gray.opacity(0.2))
                .foregroundColor(message.role == .user ? .white : .primary)
                .clipShape(RoundedRectangle(cornerRadius: 16))
            if message.role != .user { Spacer(minLength: 48) }
        }
    }
}

#Preview {
    MessageBubble(message: ChatMessage(
        id: "1",
        content: "Hello",
        role: .user,
        timestamp: Date(),
        attachments: nil
    ))
}
