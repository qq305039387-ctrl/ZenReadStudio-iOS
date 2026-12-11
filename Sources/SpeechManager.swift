import AVFoundation
import MediaPlayer
import SwiftUI

@MainActor
class SpeechManager: NSObject, ObservableObject, AVSpeechSynthesizerDelegate {
    @Published var isSpeaking = false
    @Published var isPaused = false
    @Published var activeParagraphIndex: Int? = nil

    private let synthesizer = AVSpeechSynthesizer()
    private var paragraphs: [String] = []
    private var currentIndex: Int = 0
    private var currentBookTitle: String = ""
    private var currentRate: Float = 0.50

    override init() {
        super.init()
        synthesizer.delegate = self
        configureAudioSession()
        configureRemoteCommands()
    }

    private func configureAudioSession() {
        let session = AVAudioSession.sharedInstance()
        do {
            try session.setCategory(.playback, mode: .spokenAudio, options: [.allowBluetooth, .allowBluetoothA2DP])
            try session.setActive(true)
        } catch {
            print("AudioSession error: \(error)")
        }
    }

    private func configureRemoteCommands() {
        let center = MPRemoteCommandCenter.shared()
        center.playCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.resume() }
            return .success
        }
        center.pauseCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.pause() }
            return .success
        }
        center.nextTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skipNext() }
            return .success
        }
        center.previousTrackCommand.addTarget { [weak self] _ in
            Task { @MainActor in self?.skipPrevious() }
            return .success
        }
    }

    private func updateNowPlaying() {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: currentBookTitle,
            MPMediaItemPropertyArtist: "静阅 Studio 朗读中",
            MPNowPlayingInfoPropertyPlaybackRate: isPaused ? 0.0 : 1.0
        ]
        if currentIndex < paragraphs.count {
            info[MPMediaItemPropertyAlbumTitle] = String(paragraphs[currentIndex].prefix(30))
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    func start(bookTitle: String, paragraphs: [String], startIndex: Int, rate: Float) {
        stop()
        self.currentBookTitle = bookTitle
        self.paragraphs = paragraphs
        self.currentIndex = max(0, min(startIndex, paragraphs.count - 1))
        self.currentRate = rate
        speakCurrent()
    }

    private func speakCurrent() {
        guard currentIndex < paragraphs.count else {
            stop()
            return
        }
        let text = paragraphs[currentIndex]
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = bestChineseVoice()
        utterance.rate = currentRate
        utterance.pitchMultiplier = 1.02
        utterance.preUtteranceDelay = 0.12
        utterance.postUtteranceDelay = 0.35

        isSpeaking = true
        isPaused = false
        activeParagraphIndex = currentIndex
        updateNowPlaying()
        synthesizer.speak(utterance)
    }

    private func bestChineseVoice() -> AVSpeechSynthesisVoice? {
        let voices = AVSpeechSynthesisVoice.speechVoices().filter { $0.language.hasPrefix("zh") }
        if let premium = voices.first(where: { $0.quality == .premium }) { return premium }
        if let enhanced = voices.first(where: { $0.quality == .enhanced }) { return enhanced }
        return AVSpeechSynthesisVoice(language: "zh-CN")
    }

    func pause() {
        if synthesizer.isSpeaking {
            synthesizer.pauseSpeaking(at: .word)
            isPaused = true
            updateNowPlaying()
        }
    }

    func resume() {
        if synthesizer.isPaused {
            synthesizer.continueSpeaking()
            isPaused = false
            updateNowPlaying()
        }
    }

    func togglePlayPause() {
        if isPaused { resume() } else { pause() }
    }

    func skipNext() {
        guard currentIndex + 1 < paragraphs.count else { return }
        synthesizer.stopSpeaking(at: .immediate)
        currentIndex += 1
        speakCurrent()
    }

    func skipPrevious() {
        guard currentIndex > 0 else { return }
        synthesizer.stopSpeaking(at: .immediate)
        currentIndex -= 1
        speakCurrent()
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
        isSpeaking = false
        isPaused = false
        activeParagraphIndex = nil
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            if self.isSpeaking && !self.isPaused {
                self.currentIndex += 1
                self.speakCurrent()
            }
        }
    }
}
