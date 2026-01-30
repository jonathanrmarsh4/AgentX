//
//  ChatView.swift
//  AgentX
//
//  Main chat interface with message list and composer.
//

import SwiftUI

struct ChatView: View {
    @StateObject private var viewModel = ChatViewModel()
    @State private var showVoiceOverlay = false

    var body: some View {
        NavigationStack {
            ZStack {
                VStack(spacing: 0) {
                    messageList
                    MessageComposer(viewModel: viewModel, onVoiceTap: { showVoiceOverlay = true })
                }
                .navigationTitle("Chat")
                .toolbar {
                    ToolbarItem(placement: .topBarTrailing) {
                        NavigationLink(destination: SettingsView()) {
                            Image(systemName: "gearshape")
                        }
                    }
                }
                if showVoiceOverlay {
                    Color.black.opacity(0.3)
                        .ignoresSafeArea()
                        .onTapGesture { showVoiceOverlay = false }
                    VoiceOverlayView(
                        onSend: { text in
                            viewModel.sendMessage(text)
                            showVoiceOverlay = false
                        },
                        onDismiss: { showVoiceOverlay = false }
                    )
                }
            }
        }
        .onAppear { viewModel.connectIfNeeded() }
        .onDisappear { viewModel.disconnect() }
    }

    private var messageList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(viewModel.messages) { message in
                        MessageBubble(message: message)
                    }
                    if viewModel.isTyping {
                        TypingIndicatorView()
                    }
                }
                .padding()
            }
            .onChange(of: viewModel.messages.count) { _ in
                if let last = viewModel.messages.last {
                    withAnimation { proxy.scrollTo(last.id, anchor: .bottom) }
                }
            }
        }
    }
}

#Preview {
    ChatView()
}
