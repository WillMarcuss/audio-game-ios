import Foundation
import SwiftUI
import Combine
import Speech
import AVFoundation

final class SpeechManager: NSObject, ObservableObject {
    @Published var recognizedText: String = ""
    @Published var gameMessage: String = "Press Start Game to begin."
    @Published var isListening: Bool = false
    @Published var authorizationStatus: String = "Checking permissions..."

    private let audioEngine = AVAudioEngine()
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let synthesizer = AVSpeechSynthesizer()

    private var finalTextHandler: ((String) -> Void)?
    private var silenceTimer: Timer?
    private var lastBestText: String = ""
    private var isFinishing = false

    override init() {
        super.init()
        requestPermissions()
    }

    func requestPermissions() {
        AVAudioSession.sharedInstance().requestRecordPermission { micGranted in
            SFSpeechRecognizer.requestAuthorization { speechStatus in
                DispatchQueue.main.async {
                    if micGranted && speechStatus == .authorized {
                        self.authorizationStatus = "Permissions granted"
                    } else {
                        self.authorizationStatus = "Permissions not granted"
                    }
                }
            }
        }
    }

    func speak(_ text: String, completion: (() -> Void)? = nil) {
        cancelListening()

        let utterance = AVSpeechUtterance(string: text)
        let voice = AVSpeechSynthesisVoice(identifier: "com.apple.voice.super-compact.en-AU.Karen")
        print("Selected voice:", voice?.name ?? "nil")
        utterance.voice = voice
        utterance.rate = 0.47

        gameMessage = text

        if let completion = completion {
            SynthDelegate.shared.completion = completion
            synthesizer.delegate = SynthDelegate.shared
        } else {
            synthesizer.delegate = nil
        }

        synthesizer.speak(utterance)
    }

    func startListening(onFinalText: @escaping (String) -> Void) {
        cancelListening()

        finalTextHandler = onFinalText
        recognizedText = ""
        lastBestText = ""
        isFinishing = false

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(
                .playAndRecord,
                mode: .spokenAudio,
                options: [.defaultToSpeaker, .allowBluetooth, .allowBluetoothA2DP]
            )
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
        } catch {
            DispatchQueue.main.async {
                self.gameMessage = "Audio session error: \(error.localizedDescription)"
            }
            return
        }

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest = recognitionRequest else {
            gameMessage = "Unable to create recognition request."
            return
        }

        recognitionRequest.shouldReportPartialResults = true

        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
            recognitionRequest.append(buffer)
        }

        audioEngine.prepare()

        do {
            try audioEngine.start()
            DispatchQueue.main.async {
                self.isListening = true
                self.gameMessage = "Listening..."
            }
        } catch {
            DispatchQueue.main.async {
                self.gameMessage = "Could not start audio engine: \(error.localizedDescription)"
            }
            return
        }

        resetSilenceTimer()

        recognitionTask = speechRecognizer?.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self = self else { return }

            if let result = result {
                let text = result.bestTranscription.formattedString

                DispatchQueue.main.async {
                    self.recognizedText = text
                }

                // Only reset the timer when the recognized text actually changes
                if !text.isEmpty && text != self.lastBestText {
                    self.lastBestText = text
                    self.resetSilenceTimer()
                }

                if result.isFinal {
                    self.completeRecognition(with: text)
                    return
                }
            }

            if let error = error {
                if self.isFinishing {
                    // Ignore expected errors while we're intentionally ending audio.
                    return
                }

                let fallback = self.lastBestText.trimmingCharacters(in: .whitespacesAndNewlines)

                if !fallback.isEmpty {
                    self.completeRecognition(with: fallback)
                } else {
                    DispatchQueue.main.async {
                        self.gameMessage = "Recognition error: \(error.localizedDescription)"
                    }
                    self.cleanupRecognition()
                }
            }
        }
    }

    func finishListening() {
        guard isListening else { return }

        isFinishing = true
        silenceTimer?.invalidate()
        silenceTimer = nil

        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }

        recognitionRequest?.endAudio()
        DispatchQueue.main.async {
            self.isListening = false
            self.gameMessage = "Processing..."
        }
    }

    func cancelListening() {
        silenceTimer?.invalidate()
        silenceTimer = nil
        isFinishing = false

        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }

        recognitionRequest?.endAudio()
        recognitionTask?.cancel()

        cleanupRecognition()
    }

    private func resetSilenceTimer() {
        DispatchQueue.main.async {
            self.silenceTimer?.invalidate()
            self.silenceTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: false) { [weak self] _ in
                guard let self = self else { return }

                let text = self.lastBestText.trimmingCharacters(in: .whitespacesAndNewlines)

                if self.isListening && !text.isEmpty {
                    self.finishListening()
                }
            }
        }
    }

    private func completeRecognition(with text: String) {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let handler = finalTextHandler

        cleanupRecognition()

        DispatchQueue.main.async {
            if cleaned.isEmpty {
                self.gameMessage = "I didn't catch that."
            } else {
                handler?(cleaned)
            }
        }
    }

    private func cleanupRecognition() {
        silenceTimer?.invalidate()
        silenceTimer = nil

        recognitionRequest = nil
        recognitionTask = nil
        finalTextHandler = nil
        isFinishing = false

        DispatchQueue.main.async {
            self.isListening = false
        }
    }
}

final class SynthDelegate: NSObject, AVSpeechSynthesizerDelegate {
    static let shared = SynthDelegate()
    var completion: (() -> Void)?

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        completion?()
        completion = nil
    }
}
