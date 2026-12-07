import Foundation
import AVFoundation
import SwiftUI
import QuickHeadlineCore

struct VoiceChoice: Identifiable, Hashable {
    var id: String
    var name: String
    var language: String
}

enum SpeechServiceError: LocalizedError {
    case playbackFailed

    var errorDescription: String? {
        switch self {
        case .playbackFailed: return L("오디오를 재생하지 못했어요.")
        }
    }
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
    /// 제목을 읽는 중이면 그 글의 ID. 문장을 읽기 시작하면 nil.
    @Published private(set) var currentTitleArticleID: UUID?
    /// 지금 읽는 단어의 본문 UTF-16 범위. 문장·글이 바뀌면 nil.
    @Published private(set) var currentSpokenRange: NSRange?

    /// Called when a queued sentence actually starts. The app records characters here.
    var onSentenceStarted: ((Sentence, UUID) -> Void)?
    /// 본문 앞에 제목을 읽을 때 시작 시점을 알린다. 글자 기록에 쓴다.
    var onTitleStarted: ((String, UUID) -> Void)?
    var onFinished: (() -> Void)?
    /// Edge 합성이 실패해 Apple 음성으로 넘어갈 때 알린다.
    var onEdgeFallback: ((String) -> Void)?

    /// 재생 큐의 한 항목. 제목은 문장 카드가 없으므로 `sentence` 가 nil 이다.
    private struct QueueItem {
        var sentence: Sentence?
        var text: String
        var articleID: UUID
    }

    private let synthesizer = AVSpeechSynthesizer()
    private var queue: [QueueItem] = []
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
    private var edgeWatchdogTask: Task<Void, Never>?
    private var edgeGeneration = 0
    private var edgeSingleShot = false
    private var edgeSingleShotText: String?
    private var edgeSingleShotConfiguration: SpeechConfiguration?
    private var edgeCurrent: QueueItem?
    private var prefetchTask: Task<Void, Never>?

    /// 문장 원문과 합성에 쓴 trim 문자열 사이의 UTF-16 오프셋.
    /// Apple delegate와 Edge cue 범위를 카드의 `Sentence.text` 좌표로 되돌린다.
    private var itemTextOffset = 0
    private var spokenCues: [SpeechCue] = []
    private var spokenCueRanges: [NSRange?] = []
    private var cueTask: Task<Void, Never>?
    private var cueIndex = -1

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

    func speakText(_ text: String, configuration: SpeechConfiguration, articleID: UUID? = nil) {
        DebugLogger.info(
            "SPEECH",
            "제목 읽기 요청 · \(configuration.usesEdge ? "Edge" : "Apple") · \(text.prefix(24))"
        )
        stopInternal(notify: false)
        self.configuration = configuration
        currentTitleArticleID = articleID
        if configuration.usesEdge {
            speakEdgeText(text, configuration: configuration)
        } else {
            speakAppleText(text, configuration: configuration)
        }
    }

    func play(
        sentences: [Sentence],
        articleID: UUID,
        intro: String? = nil,
        configuration: SpeechConfiguration
    ) {
        guard !sentences.isEmpty else { return }
        stopInternal(notify: false)
        self.configuration = configuration
        var items: [QueueItem] = []
        if let intro {
            let trimmed = intro.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                items.append(QueueItem(sentence: nil, text: trimmed, articleID: articleID))
            }
        }
        items.append(contentsOf: sentences.map {
            QueueItem(sentence: $0, text: $0.text, articleID: articleID)
        })
        queue = items
        currentArticleID = articleID
        DebugLogger.info(
            "SPEECH",
            "재생 시작 · \(configuration.usesEdge ? "Edge" : "Apple") · installed=\(EdgeTTS.isInstalled) · 제목 포함=\(intro != nil)"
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
        currentSpokenRange = nil
        itemTextOffset = Self.leadingTrimOffset(of: text)
        synthesizer.speak(utterance)
        Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 250_000_000)
            guard let self else { return }
            DebugLogger.info(
                "SPEECH",
                "Apple 재생 확인 · isSpeaking=\(self.synthesizer.isSpeaking) · active=\(self.activeUtterance != nil)"
            )
        }
    }

    private func advanceAppleQueue() {
        guard !queue.isEmpty else {
            finish()
            return
        }
        let next = queue.removeFirst()
        currentSentenceID = next.sentence?.id
        currentArticleID = next.articleID
        currentTitleArticleID = next.sentence == nil ? next.articleID : nil
        currentSpokenRange = nil
        itemTextOffset = Self.leadingTrimOffset(of: next.text)
        if let sentence = next.sentence {
            onSentenceStarted?(sentence, next.articleID)
        } else {
            onTitleStarted?(next.text, next.articleID)
        }
        let utterance = makeUtterance(next.text, configuration: configuration)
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
        edgeWatchdogTask?.cancel()
        edgeWatchdogTask = nil
        cueTask?.cancel()
        cueTask = nil
        spokenCues = []
        spokenCueRanges = []
        cueIndex = -1
        edgePlayer?.stop()
        edgePlayer = nil
        edgeSingleShotText = nil
        edgeSingleShotConfiguration = nil
        return edgeGeneration
    }

    /// Edge 합성이 너무 오래 걸리면 카드가 사라지기 전에 Apple 음성으로 읽는다.
    /// 합성 프로세스는 그대로 두어 다음 재생을 위해 캐시를 채운다.
    private func startEdgeWatchdog(
        generation: Int,
        singleShot: Bool,
        text: String?,
        configuration: SpeechConfiguration?,
        timeout: TimeInterval = 8
    ) {
        edgeWatchdogTask?.cancel()
        edgeWatchdogTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            guard let self, !Task.isCancelled else { return }
            guard self.edgeGeneration == generation, self.edgePlayer == nil else { return }
            DebugLogger.warn(
                "SPEECH",
                "Edge 합성 지연 · \(Int(timeout))s — Apple 음성으로 전환"
            )
            self.edgeGeneration += 1
            self.edgeTask?.cancel()
            self.edgeTask = nil
            self.edgeWatchdogTask = nil
            if singleShot, let text, let configuration {
                self.onEdgeFallback?(L("Edge 음성이 늦어 Apple 음성으로 읽어요"))
                self.speakAppleText(text, configuration: configuration)
            } else {
                self.fallbackToApple(message: L("Edge 음성이 늦어 Apple 음성으로 전환"))
            }
        }
    }

    private func speakEdgeText(_ text: String, configuration: SpeechConfiguration) {
        isSpeaking = true
        currentSentenceID = nil
        currentSpokenRange = nil
        itemTextOffset = Self.leadingTrimOffset(of: text)
        edgeSingleShot = true
        edgeCurrent = nil
        let generation = beginEdgeGeneration()
        edgeSingleShotText = text
        edgeSingleShotConfiguration = configuration
        startEdgeWatchdog(
            generation: generation,
            singleShot: true,
            text: text,
            configuration: configuration
        )
        DebugLogger.info("SPEECH", "Edge 합성 시작 · gen=\(generation) · \(text.prefix(24))")
        edgeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let url = try await EdgeTTSClient.shared.synthesize(
                    text: text,
                    voice: configuration.edgeVoice,
                    ratePercent: configuration.edgeRatePercent
                )
                guard self.edgeGeneration == generation else { return }
                try self.playEdge(
                    url: url,
                    generation: generation,
                    singleShot: true,
                    text: text,
                    configuration: configuration
                )
            } catch {
                guard self.edgeGeneration == generation else { return }
                self.edgeWatchdogTask?.cancel()
                self.edgeWatchdogTask = nil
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
        currentSentenceID = next.sentence?.id
        currentArticleID = next.articleID
        currentTitleArticleID = next.sentence == nil ? next.articleID : nil
        currentSpokenRange = nil
        itemTextOffset = Self.leadingTrimOffset(of: next.text)
        if let sentence = next.sentence {
            onSentenceStarted?(sentence, next.articleID)
        } else {
            onTitleStarted?(next.text, next.articleID)
        }
        isSpeaking = true
        edgeSingleShot = false
        edgeCurrent = next
        let generation = beginEdgeGeneration()
        startEdgeWatchdog(
            generation: generation,
            singleShot: false,
            text: nil,
            configuration: configuration
        )
        edgeTask = Task { [weak self] in
            guard let self else { return }
            do {
                let url = try await EdgeTTSClient.shared.synthesize(
                    text: next.text,
                    voice: configuration.edgeVoice,
                    ratePercent: configuration.edgeRatePercent
                )
                guard self.edgeGeneration == generation else { return }
                try self.playEdge(
                    url: url,
                    generation: generation,
                    singleShot: false,
                    text: next.text,
                    configuration: configuration
                )
            } catch {
                guard self.edgeGeneration == generation else { return }
                self.edgeWatchdogTask?.cancel()
                self.edgeWatchdogTask = nil
                DebugLogger.warn(
                    "SPEECH",
                    "Edge 합성 실패, Apple 음성으로 전환 · \(error.localizedDescription)",
                    code: (error as? EdgeTTSError)?.code ?? "E-MACOS-AUDIO-0103"
                )
                self.fallbackToApple(message: error.localizedDescription)
            }
        }
    }

    private func playEdge(
        url: URL,
        generation: Int,
        singleShot: Bool,
        text: String,
        configuration: SpeechConfiguration
    ) throws {
        DebugLogger.info("SPEECH", "Edge MP3 재생 · \(url.lastPathComponent.prefix(10)) · gen=\(generation)")
        edgeWatchdogTask?.cancel()
        edgeWatchdogTask = nil
        let player = try AVAudioPlayer(contentsOf: url)
        player.delegate = self
        player.prepareToPlay()
        edgePlayer = player
        edgeSingleShot = singleShot
        let started = player.play()
        isSpeaking = true
        DebugLogger.info(
            "SPEECH",
            "Edge play()=\(started) · duration=\(String(format: "%.1f", player.duration))s"
        )
        guard started else {
            edgePlayer = nil
            player.stop()
            throw SpeechServiceError.playbackFailed
        }
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let cues = EdgeTTSClient.shared.cues(
            text: clean,
            voice: configuration.edgeVoice,
            ratePercent: configuration.edgeRatePercent
        )
        startCueTracking(player: player, text: clean, cues: cues)
        DebugLogger.info("SPEECH", "Edge 단어 타이밍 · cue=\(cues.count)")
        // play()가 true여도 출력 장치가 준비되지 않아 실제로 시작하지 않는 경우가 있다.
        // 0.6초 뒤에도 재생 위치가 0이면 Apple 음성으로 넘어간다.
        Task { @MainActor [weak self, weak player] in
            try? await Task.sleep(nanoseconds: 600_000_000)
            guard let self, let player, self.edgePlayer === player else { return }
            DebugLogger.info(
                "SPEECH",
                "Edge 재생 확인 · isPlaying=\(player.isPlaying) · current=\(String(format: "%.2f", player.currentTime))s"
            )
            guard !player.isPlaying, player.currentTime < 0.05 else { return }
            self.edgePlayer = nil
            player.stop()
            if self.edgeSingleShot,
               let text = self.edgeSingleShotText,
               let configuration = self.edgeSingleShotConfiguration {
                self.edgeSingleShotText = nil
                self.edgeSingleShotConfiguration = nil
                self.onEdgeFallback?(L("오디오를 시작하지 못해 Apple 음성으로 읽어요"))
                self.speakAppleText(text, configuration: configuration)
            } else {
                self.fallbackToApple(message: L("오디오를 시작하지 못했어요"))
            }
        }
    }

    private func fallbackToApple(message: String) {
        onEdgeFallback?(message)
        let pending = queue
        var resumed = pending
        if let current = edgeCurrent {
            resumed.insert(current, at: 0)
        }
        queue = resumed
        edgeCurrent = nil
        cueTask?.cancel()
        cueTask = nil
        spokenCues = []
        spokenCueRanges = []
        cueIndex = -1
        currentSpokenRange = nil
        edgePlayer?.stop()
        edgePlayer = nil
        advanceAppleQueue()
    }

    // MARK: - Cue tracking

    /// Edge 오디오의 재생 위치를 0.1초 간격으로 단어 cue 에 맞춘다.
    /// cue 가 없으면(구버전 캐시·CLI 폴백) 아무 것도 하지 않는다.
    private func startCueTracking(player: AVAudioPlayer, text: String, cues: [SpeechCue]) {
        cueTask?.cancel()
        cueTask = nil
        spokenCues = cues
        spokenCueRanges = cues.isEmpty ? [] : SpeechCueMapper.ranges(cues: cues, in: text)
        cueIndex = -1
        currentSpokenRange = nil
        guard !cues.isEmpty else { return }
        cueTask = Task { @MainActor [weak self, weak player] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 100_000_000)
                guard let self, let player, self.edgePlayer === player else { return }
                self.updateCue(at: player.currentTime)
            }
        }
    }

    private func updateCue(at time: TimeInterval) {
        guard !spokenCues.isEmpty else { return }
        var index = -1
        for (offset, cue) in spokenCues.enumerated() {
            guard cue.start <= time + 0.02 else { break }
            index = offset
        }
        guard index != cueIndex else { return }
        cueIndex = index
        guard index >= 0, index < spokenCueRanges.count,
              let range = spokenCueRanges[index] else {
            currentSpokenRange = nil
            return
        }
        currentSpokenRange = NSRange(
            location: range.location + itemTextOffset,
            length: range.length
        )
    }

    /// `trimmingCharacters` 가 지운 앞쪽 공백의 UTF-16 길이.
    /// Apple delegate·Edge cue 범위를 카드의 `Sentence.text` 좌표로 되돌린다.
    private static func leadingTrimOffset(of text: String) -> Int {
        var offset = 0
        for character in text {
            guard character.isWhitespace else { break }
            offset += character.utf16.count
        }
        return offset
    }

    // MARK: - Finish

    private func finish() {
        edgeGeneration += 1
        edgeTask = nil
        edgeWatchdogTask?.cancel()
        edgeWatchdogTask = nil
        cueTask?.cancel()
        cueTask = nil
        spokenCues = []
        spokenCueRanges = []
        cueIndex = -1
        edgePlayer?.stop()
        edgePlayer = nil
        edgeCurrent = nil
        edgeSingleShotText = nil
        edgeSingleShotConfiguration = nil
        isSpeaking = false
        currentSentenceID = nil
        currentArticleID = nil
        currentTitleArticleID = nil
        currentSpokenRange = nil
        activeUtterance = nil
        onFinished?()
    }

    private func stopInternal(notify: Bool) {
        queue.removeAll()
        edgeGeneration += 1
        edgeTask?.cancel()
        edgeTask = nil
        edgeWatchdogTask?.cancel()
        edgeWatchdogTask = nil
        cueTask?.cancel()
        cueTask = nil
        spokenCues = []
        spokenCueRanges = []
        cueIndex = -1
        prefetchTask?.cancel()
        prefetchTask = nil
        edgePlayer?.stop()
        edgePlayer = nil
        edgeCurrent = nil
        edgeSingleShotText = nil
        edgeSingleShotConfiguration = nil
        activeUtterance = nil
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        let wasSpeaking = isSpeaking
        isSpeaking = false
        currentSentenceID = nil
        currentArticleID = nil
        currentTitleArticleID = nil
        currentSpokenRange = nil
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
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        Task { @MainActor in
            DebugLogger.info("SPEECH", "Apple 발화 시작 · \(utterance.speechString.prefix(24))")
        }
    }

    /// Apple 음성이 지금 읽는 단어 범위. utterance 문자열은 trim 된 상태라
    /// 카드 원문 좌표로 되돌려 `currentSpokenRange` 에 넣는다.
    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        Task { @MainActor in
            guard self.activeUtterance === utterance else { return }
            self.currentSpokenRange = NSRange(
                location: characterRange.location + self.itemTextOffset,
                length: characterRange.length
            )
        }
    }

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
            DebugLogger.info("SPEECH", "Edge 재생 종료 · successfully=\(flag)")
            if !flag, self.edgeSingleShot,
               let text = self.edgeSingleShotText,
               let configuration = self.edgeSingleShotConfiguration {
                self.edgeSingleShotText = nil
                self.edgeSingleShotConfiguration = nil
                self.onEdgeFallback?(L("오디오를 끝까지 읽지 못했어요"))
                self.speakAppleText(text, configuration: configuration)
                return
            }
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
            DebugLogger.warn("SPEECH", "Edge 디코드 오류 · \(message)")
            if self.edgeSingleShot,
               let text = self.edgeSingleShotText,
               let configuration = self.edgeSingleShotConfiguration {
                self.edgeSingleShotText = nil
                self.edgeSingleShotConfiguration = nil
                self.onEdgeFallback?(message)
                self.speakAppleText(text, configuration: configuration)
            } else if self.edgeSingleShot {
                self.finish()
            } else {
                self.fallbackToApple(message: message)
            }
        }
    }
}
