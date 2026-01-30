//
//  MessageComposer.swift
//  AgentX
//

import SwiftUI

struct MessageComposer: View {
    @ObservedObject var viewModel: ChatViewModel
    var onVoiceTap: () -> Void = {}
    @State private var draft = ""

    var body: some View {
        HStack(spacing: 8) {
            Button {
                onVoiceTap()
            } label: {
                Image(systemName: "mic.fill")
                    .font(.title2)
            }
            TextField("Message", text: $draft, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)
            Button {
                viewModel.sendMessage(draft)
                draft = ""
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title2)
            }
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
        .padding()
        .background(Color(.systemBackground))
    }
}
