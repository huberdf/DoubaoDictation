import Foundation
import Speech
import AVFoundation
import AppKit

class SpeechManager: ObservableObject {
    @Published var isRecording = false
    @Published var transcribedText = ""
    @Published var audioLevel: Float = 0
    @Published var statusMessage = ""
    @Published var errorMessage = ""
    @Published var hasPermission = false

    private let speechRecognizer: SFSpeechRecognizer
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?
    private let audioEngine = AVAudioEngine()

    init() {
        if let r = SFSpeechRecognizer(locale: Locale(identifier: "zh-CN")), r.isAvailable {
            speechRecognizer = r
        } else {
            speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))!
        }
        checkPermissions()
    }

    func checkPermissions() {
        let speechStatus = SFSpeechRecognizer.authorizationStatus()
        DispatchQueue.main.async {
            self.hasPermission = (speechStatus == .authorized)
            if speechStatus == .notDetermined {
                self.statusMessage = "请授权语音识别"
            } else if speechStatus != .authorized {
                self.errorMessage = "请在系统设置→隐私与安全性→语音识别中授权"
            }
        }
    }

    func requestPermissions() {
        SFSpeechRecognizer.requestAuthorization { [weak self] status in
            DispatchQueue.main.async {
                self?.hasPermission = (status == .authorized)
                if status == .authorized {
                    self?.statusMessage = "授权成功"
                    self?.errorMessage = ""
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        self?.statusMessage = ""
                    }
                } else {
                    self?.errorMessage = "请在系统设置→隐私与安全性→语音识别中授权"
                }
            }
        }

        // 同时请求麦克风权限
        AVCaptureDevice.requestAccess(for: .audio) { _ in }
    }

    func toggleRecording() {
        if isRecording { stopRecording() } else { startRecording() }
    }

    func startRecording() {
        // 检查权限
        let speechStatus = SFSpeechRecognizer.authorizationStatus()
        if speechStatus == .notDetermined {
            requestPermissions()
            return
        } else if speechStatus != .authorized {
            errorMessage = "请在系统设置→隐私与安全性→语音识别中授权"
            return
        }

        recognitionTask?.cancel()
        recognitionTask = nil
        recognitionRequest = nil

        transcribedText = ""
        statusMessage = "正在听..."
        errorMessage = ""

        let request = SFSpeechAudioBufferRecognitionRequest()
        request.shouldReportPartialResults = true
        recognitionRequest = request

        let inputNode = audioEngine.inputNode
        let fmt = inputNode.outputFormat(forBus: 0)
        guard fmt.channelCount > 0 else {
            errorMessage = "未检测到麦克风"
            return
        }

        inputNode.removeTap(onBus: 0)
        inputNode.installTap(onBus: 0, bufferSize: 1024, format: fmt) { [weak self] buffer, _ in
            request.append(buffer)
            guard let data = buffer.floatChannelData?[0] else { return }
            let n = Int(buffer.frameLength)
            var sum: Float = 0
            for i in 0..<n { sum += abs(data[i]) }
            let avg = sum / Float(n)
            DispatchQueue.main.async { self?.audioLevel = avg }
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
        } catch {
            errorMessage = "音频引擎启动失败"
            return
        }

        recognitionTask = speechRecognizer.recognitionTask(with: request) { [weak self] result, error in
            guard let self = self else { return }
            if let result = result {
                DispatchQueue.main.async {
                    self.transcribedText = result.bestTranscription.formattedString
                }
            }
            if error != nil || result?.isFinal == true {
                DispatchQueue.main.async {
                    self.recognitionRequest = nil
                    self.recognitionTask = nil
                }
            }
        }

        isRecording = true
        NotificationCenter.default.post(
            name: .init("PanelResize"), object: nil,
            userInfo: ["size": NSSize(width: 320, height: 240)]
        )
    }

    func stopRecording() {
        guard isRecording else { return }

        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil

        isRecording = false
        audioLevel = 0

        if !transcribedText.isEmpty {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(transcribedText, forType: .string)
            statusMessage = "已复制到剪贴板"

            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in
                guard let self = self, !self.isRecording else { return }
                self.statusMessage = ""
                self.transcribedText = ""
                NotificationCenter.default.post(
                    name: .init("PanelResize"), object: nil,
                    userInfo: ["size": NSSize(width: 88, height: 88)]
                )
            }
        } else {
            statusMessage = ""
            NotificationCenter.default.post(
                name: .init("PanelResize"), object: nil,
                userInfo: ["size": NSSize(width: 88, height: 88)]
            )
        }
    }
}
