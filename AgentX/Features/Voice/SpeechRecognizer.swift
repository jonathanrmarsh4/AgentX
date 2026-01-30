//
//  SpeechRecognizer.swift
//  AgentX
//
//  On-device speech-to-text via Apple Speech framework.
//

import Foundation
import Speech
import AVFoundation

@MainActor
final class SpeechRecognizer: ObservableObject {
    @Published var transcript: String = ""
    @Published var isRecording = false
    @Published var permissionDenied = false
    @Published var errorMessage: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()

    init() {}

    func requestPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { [weak self] status in
                Task { @MainActor in
                    guard let self = self else { continuation.resume(returning: false); return }
                    switch status {
                    case .authorized:
                        self.permissionDenied = false
                        continuation.resume(returning: true)
                    case .denied:
                        self.permissionDenied = true
                        self.errorMessage = "Speech recognition denied"
                        continuation.resume(returning: false)
                    case .restricted:
                        self.permissionDenied = true
                        self.errorMessage = "Speech recognition restricted"
                        continuation.resume(returning: false)
                    case .notDetermined:
                        continuation.resume(returning: false)
                    @unknown default:
                        continuation.resume(returning: false)
                    }
                }
            }
        }
    }

    func startRecording() async {
        guard recognizer?.isAvailable == true else {
            errorMessage = "Recognizer unavailable"
            return
        }
        guard await requestPermission() else { return }
        transcript = ""
        errorMessage = nil
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)
            recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
            recognitionRequest?.shouldReportPartialResults = true
            recognitionRequest?.requiresOnDeviceRecognition = true
            guard let request = recognitionRequest else { return }
            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                self?.recognitionRequest?.append(buffer)
            }
            audioEngine.prepare()
            try audioEngine.start()
            isRecording = true
            recognitionTask = recognizer?.recognitionTask(with: request) { [weak self] result, err in
                Task { @MainActor in
                    if let result = result {
                        self?.transcript = result.bestTranscription.formattedString
                    }
                    if result?.isFinal == true || err != nil {
                        self?.stopRecording()
                    }
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    func stopRecording() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isRecording = false
    }
}
