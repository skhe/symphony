import AVFoundation
import Combine
import Foundation
import Speech

@MainActor
final class TranscriptionViewModel: NSObject, ObservableObject, TypelessCoreTranscriberDelegate {
    @Published private(set) var transcript: String = ""
    @Published private(set) var isRecording: Bool = false
    @Published private(set) var statusMessage: String = "Permission required"
    @Published private(set) var errorMessage: String?

    private let transcriber = TypelessCoreTranscriber(localeIdentifier: "en-US")

    override init() {
        super.init()
        transcriber.delegate = self
    }

    func preparePermissions() {
        requestSpeechAuthorization()
    }

    func toggleRecording() {
        if isRecording {
            stopRecording()
        } else {
            startRecording()
        }
    }

    private func startRecording() {
        errorMessage = nil
        transcript = ""
        transcriber.start()
    }

    private func stopRecording() {
        transcriber.stop()
    }

    private func requestSpeechAuthorization() {
        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            Task { @MainActor in
                switch authStatus {
                case .authorized:
                    self?.requestMicrophoneAuthorization()
                case .denied:
                    self?.statusMessage = "Permission required"
                    self?.errorMessage = "Speech recognition permission denied."
                case .restricted:
                    self?.statusMessage = "Permission required"
                    self?.errorMessage = "Speech recognition restricted on this Mac."
                case .notDetermined:
                    self?.statusMessage = "Permission required"
                    self?.errorMessage = "Speech recognition permission not determined."
                @unknown default:
                    self?.statusMessage = "Error"
                    self?.errorMessage = "Unknown speech permission state."
                }
            }
        }
    }

    private func requestMicrophoneAuthorization() {
        AVCaptureDevice.requestAccess(for: .audio) { [weak self] granted in
            Task { @MainActor in
                if granted {
                    self?.statusMessage = "Ready"
                } else {
                    self?.statusMessage = "Permission required"
                    self?.errorMessage = "Microphone permission denied."
                }
            }
        }
    }

    func transcriberDidStart() {
        isRecording = true
        statusMessage = "Recording..."
    }

    func transcriberDidStop() {
        isRecording = false
        if errorMessage == nil {
            statusMessage = "Ready"
        }
    }

    func transcriberDidUpdateTranscript(_ text: String, isFinal: Bool) {
        transcript = text
        if isFinal {
            statusMessage = "Finished"
        }
    }

    func transcriberDidFail(_ message: String) {
        errorMessage = message
    }
}
