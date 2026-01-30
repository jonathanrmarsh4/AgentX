//
//  VoiceOverlayView.swift
//  AgentX
//
//  Push-to-talk voice input overlay.
//

import SwiftUI

struct VoiceOverlayView: View {
    @StateObject private var recognizer = SpeechRecognizer()
    @StateObject private var tts = TextToSpeechService.shared
    var onSend: (String) -> Void
    var onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                Spacer()
                Button("Close") { onDismiss() }
                    .padding()
            }
            Spacer()
            if recognizer.isRecording {
                Text(recognizer.transcript.isEmpty ? "Listening…" : recognizer.transcript)
                    .padding()
                    .frame(maxWidth: .infinity)
                    .background(Color.gray.opacity(0.2))
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                    .padding(.horizontal)
            }
            if let err = recognizer.errorMessage {
                Text(err).foregroundStyle(.red).font(.caption)
            }
            ZStack {
                Circle()
                    .fill(recognizer.isRecording ? Color.red.opacity(0.8) : Color.blue.opacity(0.8))
                    .frame(width: 80, height: 80)
                Image(systemName: recognizer.isRecording ? "stop.fill" : "mic.fill")
                    .font(.title)
                    .foregroundColor(.white)
            }
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !recognizer.isRecording {
                            Task { await recognizer.startRecording() }
                        }
                    }
                    .onEnded { _ in
                        if recognizer.isRecording {
                            recognizer.stopRecording()
                            let text = recognizer.transcript.trimmingCharacters(in: .whitespacesAndNewlines)
                            if !text.isEmpty {
                                onSend(text)
                            }
                        }
                    }
            )
            Text(recognizer.isRecording ? "Release to send" : "Hold to talk")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding()
    }
}

#Preview {
    VoiceOverlayView(onSend: { _ in }, onDismiss: {})
}
