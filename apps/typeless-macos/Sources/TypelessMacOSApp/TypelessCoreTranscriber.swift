import AVFoundation
import Foundation
import Speech

@MainActor
protocol TypelessCoreTranscriberDelegate: AnyObject {
    func transcriberDidStart()
    func transcriberDidStop()
    func transcriberDidUpdateTranscript(_ text: String, isFinal: Bool)
    func transcriberDidFail(_ message: String)
}

@MainActor
final class TypelessCoreTranscriber {
    weak var delegate: TypelessCoreTranscriberDelegate?

    private let audioEngine = AVAudioEngine()
    private let speechRecognizer: SFSpeechRecognizer?
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    init(localeIdentifier: String = "en-US") {
        speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: localeIdentifier))
    }

    var isAvailable: Bool {
        speechRecognizer?.isAvailable == true
    }

    func start() {
        guard isAvailable else {
            delegate?.transcriberDidFail("Speech recognizer is unavailable.")
            return
        }

        do {
            recognitionTask?.cancel()
            recognitionTask = nil

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let format = inputNode.outputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { [weak self] buffer, _ in
                self?.recognitionRequest?.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()
            delegate?.transcriberDidStart()

            recognitionTask = speechRecognizer?.recognitionTask(with: request) { [weak self] result, error in
                guard let self else { return }
                if let result {
                    self.delegate?.transcriberDidUpdateTranscript(result.bestTranscription.formattedString, isFinal: result.isFinal)
                }

                if let error {
                    self.delegate?.transcriberDidFail(error.localizedDescription)
                    self.stop()
                }
            }
        } catch {
            delegate?.transcriberDidFail(error.localizedDescription)
            stop()
        }
    }

    func stop() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        delegate?.transcriberDidStop()
    }
}
