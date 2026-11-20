import Foundation
import AVFoundation
import SwiftUI
import QuickHeadlineCore

struct VoiceChoice: Identifiable, Hashable {
    var id: String
    var name: String
    var language: String
}

/// 한 번의 읽기에 적용할 엔진·목소리·배속 묶음.
struct SpeechConfiguration {
    var language: ContentLanguage
    var engine: TTSEngine
    var appleRate: Double
    var appleVoice: String?
    var edgeVoice: String
    var edgeRate: Double

    var usesEdge: Bool {
        switch engine {
        case .apple: return false
        case .edge, .automatic: return EdgeTTS.isInstalled
        }
    }

    var edgeRatePercent: Int { EdgeTTS.ratePercent(edgeRate) }
}

@MainActor
final class SpeechService: NSObject, ObservableObject {
    @Published private(set) var isSpeaking = false
    @Published private(set) var currentSentenceID: UUID?
    @Published private(set) var currentArticleID: UUID?

    /// Called when a queued sentence actually starts. The app records characters here.
    var onSentenceStarted: ((Sentence, UUID) -> Void)?
    var onFinished: (() -> Void)?
    /// Edge 합성이 실패해 Apple 음성으로 넘어갈 때 알린다.
    var onEdgeFallback: ((String) -> Void)?

    private let synthesizer = AVSpeechSynthesizer()
    private var queue: [(sentence: Sentence, articleID: UUID)] = []
    private var activeUtterance: AVSpeechUtterance?
    private var configuration = SpeechConfiguration(
        language: .japanese,
        engine: .apple,
        appleRate: 0.7,
        appleVoice: nil,
        edgeVoice: EdgeTTS.japaneseVoice,
        edgeRate: 1.0
    )

    private var edgePlayer: AVAudioPlayer?
    private var edgeTask: Task<Void, Never>?
    private var edgeGeneration = 0
    private var edgeSingleShot = false
    private var edgeCurrent: (sentence: Sentence, articleID: UUID)?
    private var prefetchTask: Task<Void, Never>?

    var availableVoices: [VoiceChoice] {
        availableVoices(for: configuration.language)
    }

    func availableVoices(for language: ContentLanguage) -> [VoiceChoice] {
        let prefix = language == .japanese ? "ja" : "en"
        let voices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.lowercased().hasPrefix(prefix) }
            .sorted { lhs, rhs in
                rank(lhs.name, language: language) < rank(rhs.name, language: language)
                    || (rank(lhs.name, language: language) == rank(rhs.name, language: language) && lhs.name < rhs.name)
            }
        if voices.isEmpty {
            return [VoiceChoice(
                id: "",
                name: language == .japanese ? L("시스템 일본어 음성") : L("시스템 영어 음성"),
                language: language.localeIdentifier
            )]
        }
        return voices.map { VoiceChoice(id: $0.identifier, name: cleanName($0.name), language: $0.language) }
    }

    var defaultVoiceName: String {
        if let id = configuration.appleVoice, let voice = AVSpeechSynthesisVoice(identifier: id) {
            return cleanName(voice.name)
        }
        let needle = configuration.language == .japanese ? "kyoko" : "samantha"
        if let match = AVSpeechSynthesisVoice.speechVoices().first(where: {
            $0.language.lowercased().hasPrefix(configuration.language == .japanese ? "ja" : "en")
                && $0.name.localizedCaseInsensitiveContains(needle)
        }) {
            return cleanName(match.name)
        }
        return availableVoices.first?.name ?? "—"
    }

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Public

    func speakText(_ text: String, configuration: SpeechConfiguration) {
        stopInternal(notify: false)
        self.configuration = configuration
        if configuration.usesEdge {
            speakEdgeText(text, configuration: configuration)
        } else {
            speakAppleText(text, configuration: configuration)
        }
    }

    func play(
        sentences: [Sentence],
        articleID: UUID,
        configuration: SpeechConfiguration
    ) {
        guard !sentences.isEmpty else { return }
        stopInternal(notify: false)
        self.configuration = configuration
        queue = sentences.map { ($0, articleID) }
        currentArticleID = articleID
        DebugLogger.info(
            "SPEECH",
            "재생 시작 · \(configuration.usesEdge ? "Edge" : "Apple") · installed=\(EdgeTTS.isInstalled)"
        )
        if configuration.usesEdge {
            advanceEdgeQueue()
        } else {
            advanceAppleQueue()
        }
    }

    func stop() {
        stopInternal(notify: true)
    }

    func toggle(
        sentences: [Sentence],
        articleID: UUID,
        configuration: SpeechConfiguration
    ) {
        if isSpeaking, currentArticleID == articleID {
            stop()
        } else {
            play(sentences: sentences, articleID: articleID, configuration: configuration)
        }
    }

    /// 다음에 열 문장을 미리 합성해 둔다. 실패는 조용히 무시한다.
    func prefetch(sentences: [Sentence], configuration: SpeechConfiguration, limit: Int = 6) {
        prefetch(texts: sentences.map(\.text), configuration: configuration, limit: limit)
    }

    func prefetch(texts: [String], configuration: SpeechConfiguration, limit: Int = 6) {
        guard configuration.usesEdge, !texts.isEmpty else { return }
        prefetchTask?.cancel()
        let picked = Array(texts.prefix(max(0, limit)))
        let voice = configuration.edgeVoice
        let percent = configuration.edgeRatePercent
        prefetchTask = Task {
            await EdgeTTSClient.shared.prefetch(
                texts: picked,
                voice: voice,
                ratePercent: percent,
                limit: limit
            )
        }
    }

    // MARK: - Apple

    private func speakAppleText(_ text: String, configuration: SpeechConfiguration) {
        DebugLogger.info("SPEECH", "Apple 음성 재생 · \(configuration.appleVoice ?? "auto")")
        let utterance = makeUtterance(text, configuration: configuration)
        activeUtterance = utterance
        isSpeaking = true
        currentSentenceID = nil
        synthesizer.speak(utterance)
    }

    private func advanceAppleQueue() {
        guard !queue.isEmpty else {
            finish()
            return
        }
        let next = queue.removeFirst()
        currentSentenceID = next.sentence.id
        currentArticleID = next.articleID
        onSentenceStarted?(next.sentence, next.articleID)
        let utterance = makeUtterance(next.sentence.text, configuration: configuration)
        activeUtterance = utterance
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    private func makeUtterance(_ text: String, configuration: SpeechConfiguration) -> AVSpeechUtterance {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let utterance = AVSpeechUtterance(string: clean)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * Float(max(0.4, min(1.2, configuration.appleRate)))
        utterance.pitchMultiplier = 1.0
        utterance.preUtteranceDelay = 0.05
        utterance.postUtteranceDelay = 0.08
        if let identifier = configuration.appleVoice,
           let voice = AVSpeechSynthesisVoice(identifier: identifier) {
            utterance.voice = voice
        } else if let automatic = AVSpeechSynthesisVoice(language: configuration.language.localeIdentifier) {
            utterance.voice = automatic
        }
        return utterance
    }

    // MARK: - Edge

    @discardableResult
    private func beginEdgeGeneration() -> Int {
        edgeGeneration += 1
        edgeTask?.cancel()
        edgeTask = nil
        edgePlayer?.stop()
        edgePlayer = nil
        return edgeGeneration
    }

    private func speakEdgeText(_ text: String, configuration: SpeechConfiguration) {
        isSpeaking = true
        currentSentenceID = nil
        edgeSingleShot = true
        edgeCurrent = nil
        let generation = beginEdgeGeneration()
        edgeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let url = try await EdgeTTSClient.shared.synthesize(
                    text: text,
                    voice: configuration.edgeVoice,
                    ratePercent: configuration.edgeRatePercent
                )
                guard self.edgeGeneration == generation else { return }
                try self.playEdge(url: url, generation: generation, singleShot: true)
            } catch {
                guard self.edgeGeneration == generation else { return }
                DebugLogger.warn(
                    "SPEECH",
                    "Edge 합성 실패, Apple 음성으로 전환 · \(error.localizedDescription)",
                    code: (error as? EdgeTTSError)?.code ?? "E-MACOS-AUDIO-0103"
                )
                self.onEdgeFallback?(error.localizedDescription)
                self.speakAppleText(text, configuration: configuration)
            }
        }
    }

    private func advanceEdgeQueue() {
        guard !queue.isEmpty else {
            finish()
            return
        }
        let next = queue.removeFirst()
        currentSentenceID = next.sentence.id
        currentArticleID = next.articleID
        onSentenceStarted?(next.sentence, next.articleID)
        isSpeaking = true
        edgeSingleShot = false
        edgeCurrent = next
        let generation = beginEdgeGeneration()
        edgeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let url = try await EdgeTTSClient.shared.synthesize(
                    text: next.sentence.text,
                    voice: configuration.edgeVoice,
                    ratePercent: configuration.edgeRatePercent
                )
                guard self.edgeGeneration == generation else { return }
                try self.playEdge(url: url, generation: generation, singleShot: false)
            } catch {
                guard self.edgeGeneration == generation else { return }
                DebugLogger.warn(
                    "SPEECH",
                    "Edge 합성 실패, Apple 음성으로 전환 · \(error.localizedDescription)",
                    code: (error as? EdgeTTSError)?.code ?? "E-MACOS-AUDIO-0103"
                )
                self.fallbackToApple(message: error.localizedDescription)
            }
        }
    }

    private func playEdge(url: URL, generation: Int, singleShot: Bool) throws {
        DebugLogger.info("SPEECH", "Edge MP3 재생 · \(url.lastPathComponent.prefix(10))")
        let player = try AVAudioPlayer(contentsOf: url)
        player.delegate = self
        edgePlayer = player
        edgeSingleShot = singleShot
        player.play()
        isSpeaking = true
    }

    private func fallbackToApple(message: String) {
        onEdgeFallback?(message)
        var pending = queue
        if let current = edgeCurrent {
            pending.insert(current, at: 0)
        }
        queue = pending
        edgeCurrent = nil
        edgePlayer?.stop()
        edgePlayer = nil
        advanceAppleQueue()
    }

    // MARK: - Finish

    private func finish() {
        edgeGeneration += 1
        edgeTask = nil
        edgePlayer?.stop()
        edgePlayer = nil
        edgeCurrent = nil
        isSpeaking = false
        currentSentenceID = nil
        currentArticleID = nil
        activeUtterance = nil
        onFinished?()
    }

    private func stopInternal(notify: Bool) {
        queue.removeAll()
        edgeGeneration += 1
        edgeTask?.cancel()
        edgeTask = nil
        prefetchTask?.cancel()
        prefetchTask = nil
        edgePlayer?.stop()
        edgePlayer = nil
        edgeCurrent = nil
        activeUtterance = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let wasSpeaking = isSpeaking
        isSpeaking = false
        currentSentenceID = nil
        currentArticleID = nil
        if notify, wasSpeaking {
            onFinished?()
        }
    }

    private func rank(_ name: String, language: ContentLanguage) -> Int {
        let lower = name.lowercased()
        if language == .japanese {
            if lower.contains("kyoko") { return 0 }
            if lower.contains("otoya") { return 1 }
            if lower.contains("o-ren") { return 2 }
        } else {
            if lower.contains("samantha") { return 0 }
            if lower.contains("daniel") { return 1 }
            if lower.contains("alex") { return 2 }
        }
        return 10
    }

    private func cleanName(_ name: String) -> String {
        name.replacingOccurrences(of: " (Enhanced)", with: "")
            .replacingOccurrences(of: " (Premium)", with: "")
    }
}

extension SpeechService: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard self.activeUtterance === utterance else { return }
            self.activeUtterance = nil
            self.advanceAppleQueue()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard self.activeUtterance === utterance else { return }
            self.stopInternal(notify: false)
        }
    }
}

extension SpeechService: AVAudioPlayerDelegate {
    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard self.edgePlayer === player else { return }
            self.edgePlayer = nil
            if self.edgeSingleShot {
                self.finish()
            } else {
                self.advanceEdgeQueue()
            }
        }
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        Task { @MainActor in
            guard self.edgePlayer === player else { return }
            self.edgePlayer = nil
            let message = error?.localizedDescription ?? L("오디오를 읽지 못했습니다")
            if self.edgeSingleShot {
                self.finish()
            } else {
                self.fallbackToApple(message: message)
            }
        }
    }
}
