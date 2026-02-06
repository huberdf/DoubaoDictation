import SwiftUI

struct ContentView: View {
    @StateObject private var speech = SpeechManager()
    @State private var pulseScale: CGFloat = 1.0

    var body: some View {
        VStack(spacing: 10) {
            if speech.isRecording || !speech.transcribedText.isEmpty || !speech.errorMessage.isEmpty || !speech.statusMessage.isEmpty {
                expandedContent
            }
            micButton
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 20)
                .fill(.ultraThinMaterial)
                .shadow(color: .black.opacity(0.15), radius: 10)
        )
        .onAppear {
            speech.checkPermissions()
            if !speech.hasPermission {
                speech.requestPermissions()
            }

            // 监听全局快捷键触发
            NotificationCenter.default.addObserver(
                forName: .init("TriggerRecording"), object: nil, queue: .main
            ) { [self] _ in
                speech.toggleRecording()
            }
        }
        .onChange(of: speech.isRecording) { _, recording in
            if recording {
                withAnimation(.easeInOut(duration: 0.8).repeatForever(autoreverses: true)) {
                    pulseScale = 1.4
                }
            } else {
                withAnimation(.easeOut(duration: 0.3)) {
                    pulseScale = 1.0
                }
            }
        }
        .onChange(of: speech.statusMessage) { _, msg in
            if !msg.isEmpty || !speech.errorMessage.isEmpty {
                NotificationCenter.default.post(
                    name: .init("PanelResize"), object: nil,
                    userInfo: ["size": NSSize(width: 280, height: 120)]
                )
            }
        }
        .onChange(of: speech.errorMessage) { _, msg in
            if !msg.isEmpty {
                NotificationCenter.default.post(
                    name: .init("PanelResize"), object: nil,
                    userInfo: ["size": NSSize(width: 280, height: 120)]
                )
            }
        }
    }

    var expandedContent: some View {
        VStack(alignment: .leading, spacing: 8) {
            if speech.isRecording {
                HStack(spacing: 8) {
                    AudioLevelBars(level: speech.audioLevel)
                    Text("正在听...")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Spacer()
                }
            }

            // 录音时或有文字时显示文字区域
            if speech.isRecording || !speech.transcribedText.isEmpty {
                ScrollView {
                    Text(speech.transcribedText.isEmpty ? "等待识别..." : speech.transcribedText)
                        .font(.system(size: 14))
                        .foregroundColor(speech.transcribedText.isEmpty ? .secondary : .primary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(.vertical, 4)
                }
                .frame(maxWidth: 300, maxHeight: 200)
            }

            if !speech.isRecording && !speech.statusMessage.isEmpty {
                Text(speech.statusMessage)
                    .font(.caption)
                    .foregroundColor(.secondary)
            }

            if !speech.errorMessage.isEmpty {
                Text(speech.errorMessage)
                    .font(.caption)
                    .foregroundColor(.red)
            }
        }
    }

    var micButton: some View {
        Button(action: { speech.toggleRecording() }) {
            ZStack {
                // 脉冲光环
                Circle()
                    .stroke(Color.red.opacity(speech.isRecording ? 0.4 : 0), lineWidth: 2)
                    .frame(width: 52, height: 52)
                    .scaleEffect(pulseScale)

                // 主按钮
                Circle()
                    .fill(speech.isRecording ? Color.red : Color.blue)
                    .frame(width: 48, height: 48)

                Image(systemName: speech.isRecording ? "stop.fill" : "mic.fill")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundColor(.white)
            }
        }
        .buttonStyle(.plain)
    }
}

struct AudioLevelBars: View {
    var level: Float
    private let weights: [CGFloat] = [0.6, 1.0, 0.8, 1.2, 0.7]

    var body: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { i in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.red)
                    .frame(width: 3, height: max(4, CGFloat(level) * 200 * weights[i]))
            }
        }
        .frame(height: 20)
        .animation(.easeOut(duration: 0.15), value: level)
    }
}
