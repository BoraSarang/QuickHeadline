import Foundation
import AVFoundation
import SwiftUI
import QuickHeadlineCore

struct VoiceChoice: Identifiable, Hashable {
    var id: String
    var name: String
    var language: String
}

@MainActor
final class SpeechService: NSObject, ObservableObject {
    @Published private(set) var isSpeaking = false
    @Published private(set) var currentSentenceID: UUID?
    @Published private(set) var currentArticleID: UUID?

    /// Called when a queued sentence actually starts. The app records characters here.
    var onSentenceStarted: ((Sentence, UUID) -> Void)?
    var onFinished: (() -> Void)?

    private let synthesizer = AVSpeechSynthesizer()
    private var queue: [(sentence: Sentence, articleID: UUID)] = []
    private var activeUtterance: AVSpeechUtterance?
    private var rateFactor: Double = 0.7
    private var voiceIdentifier: String?

    var availableVoices: [VoiceChoice] {
        let voices = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.lowercased().hasPrefix("ja") }
            .sorted { lhs, rhs in
                rank(lhs.name) < rank(rhs.name) || (rank(lhs.name) == rank(rhs.name) && lhs.name < rhs.name)
            }
        if voices.isEmpty {
            return [VoiceChoice(id: "", name: L("시스템 일본어 음성"), language: "ja-JP")]
        }
        return voices.map { VoiceChoice(id: $0.identifier, name: cleanName($0.name), language: $0.language) }
    }

    var defaultVoiceName: String {
        if let id = voiceIdentifier, let voice = AVSpeechSynthesisVoice(identifier: id) {
            return cleanName(voice.name)
        }
        if let kyoko = AVSpeechSynthesisVoice.speechVoices().first(where: {
            $0.language.lowercased().hasPrefix("ja") && $0.name.localizedCaseInsensitiveContains("kyoko")
        }) {
            return cleanName(kyoko.name)
        }
        return availableVoices.first?.name ?? "—"
    }

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Public

    func speakText(_ text: String, rateFactor: Double, voiceIdentifier: String?) {
        stopInternal(notify: false)
        let utterance = makeUtterance(text, rateFactor: rateFactor, voiceIdentifier: voiceIdentifier)
        activeUtterance = utterance
        isSpeaking = true
        currentSentenceID = nil
        synthesizer.speak(utterance)
    }

    func play(
        sentences: [Sentence],
        articleID: UUID,
        rateFactor: Double,
        voiceIdentifier: String?
    ) {
        guard !sentences.isEmpty else { return }
        stopInternal(notify: false)
        self.rateFactor = rateFactor
        self.voiceIdentifier = voiceIdentifier
        queue = sentences.map { ($0, articleID) }
        currentArticleID = articleID
        advanceQueue()
    }

    func stop() {
        stopInternal(notify: true)
    }

    func toggle(
        sentences: [Sentence],
        articleID: UUID,
        rateFactor: Double,
        voiceIdentifier: String?
    ) {
        if isSpeaking, currentArticleID == articleID {
            stop()
        } else {
            play(
                sentences: sentences,
                articleID: articleID,
                rateFactor: rateFactor,
                voiceIdentifier: voiceIdentifier
            )
        }
    }

    // MARK: - Queue

    private func advanceQueue() {
        guard !queue.isEmpty else {
            finish()
            return
        }
        let next = queue.removeFirst()
        currentSentenceID = next.sentence.id
        currentArticleID = next.articleID
        onSentenceStarted?(next.sentence, next.articleID)
        let utterance = makeUtterance(
            next.sentence.text,
            rateFactor: rateFactor,
            voiceIdentifier: voiceIdentifier
        )
        activeUtterance = utterance
        isSpeaking = true
        synthesizer.speak(utterance)
    }

    private func makeUtterance(
        _ text: String,
        rateFactor: Double,
        voiceIdentifier: String?
    ) -> AVSpeechUtterance {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let utterance = AVSpeechUtterance(string: clean)
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * Float(max(0.4, min(1.2, rateFactor)))
        utterance.pitchMultiplier = 1.0
        utterance.preUtteranceDelay = 0.05
        utterance.postUtteranceDelay = 0.08
        if let identifier = voiceIdentifier, let voice = AVSpeechSynthesisVoice(identifier: identifier) {
            utterance.voice = voice
        } else if let automatic = AVSpeechSynthesisVoice(language: "ja-JP") {
            utterance.voice = automatic
        }
        return utterance
    }

    private func finish() {
        isSpeaking = false
        currentSentenceID = nil
        currentArticleID = nil
        activeUtterance = nil
        onFinished?()
    }

    private func stopInternal(notify: Bool) {
        queue.removeAll()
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

    private func rank(_ name: String) -> Int {
        let lower = name.lowercased()
        if lower.contains("kyoko") { return 0 }
        if lower.contains("otoya") { return 1 }
        if lower.contains("o-ren") { return 2 }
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
            self.advanceQueue()
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            guard self.activeUtterance === utterance else { return }
            self.stopInternal(notify: false)
        }
    }
}
