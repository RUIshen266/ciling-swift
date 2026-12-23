import AVFoundation

/// 单词朗读：系统原生语音合成（离线可用，零延迟）。
final class SpeechManager {
    static let shared = SpeechManager()

    private let synth = AVSpeechSynthesizer()
    private var lastSpoken = ""
    private var lastAt = Date.distantPast

    func speak(_ word: String) {
        let text = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        // 同一单词 350ms 内重复点只播一次，避免连点叠音
        if text == lastSpoken && Date().timeIntervalSince(lastAt) < 0.35 { return }
        lastSpoken = text
        lastAt = Date()

        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? AVAudioSession.sharedInstance().setActive(true)

        if synth.isSpeaking {
            synth.stopSpeaking(at: .immediate)
        }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = 0.42
        utterance.pitchMultiplier = 1.0
        synth.speak(utterance)
    }
}
