import Foundation

// MARK: - Game modes

public enum GameMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case kanaMatch
    case wordMatch
    case sentenceScramble
    case kanaPath
    case hiddenFind
    case sentenceWorkshop
    case wordChain
    case kanaListen
    case sentenceRecall
    case spotDiff
    case memory
    case kanaBingo

    public var id: String { rawValue }
}

public struct GameAvailability: Equatable, Sendable {
    public var mode: GameMode
    public var materialCount: Int
    public var pairCount: Int
    public var isAvailable: Bool
    public var language: ContentLanguage?

    public init(
        mode: GameMode,
        materialCount: Int,
        pairCount: Int,
        isAvailable: Bool,
        language: ContentLanguage? = nil
    ) {
        self.mode = mode
        self.materialCount = materialCount
        self.pairCount = pairCount
        self.isAvailable = isAvailable
        self.language = language
    }
}

// MARK: - Materials

public enum KanaScript: String, Codable, CaseIterable, Sendable {
    case hiragana
    case katakana

    public static func of(_ character: String) -> KanaScript? {
        guard character.count == 1, let scalar = character.unicodeScalars.first else { return nil }
        switch scalar.value {
        case 0x3041...0x3096: return .hiragana
        case 0x30A1...0x30FA: return .katakana
        default: return nil
        }
    }
}

public struct KanaPair: Identifiable, Hashable, Sendable {
    public var id: String { character }
    public var character: String
    public var reading: String
    public var script: KanaScript
    public var sourceTitle: String?

    public init(character: String, reading: String, script: KanaScript, sourceTitle: String? = nil) {
        self.character = character
        self.reading = reading
        self.script = script
        self.sourceTitle = sourceTitle
    }
}

public struct WordPair: Identifiable, Hashable, Sendable {
    public var id: String { language.rawValue + "|" + word }
    public var word: String
    public var reading: String
    public var meaning: String
    public var language: ContentLanguage
    public var tappedAt: Date
    public var sourceTitle: String?

    public init(
        word: String,
        reading: String,
        meaning: String,
        language: ContentLanguage,
        tappedAt: Date,
        sourceTitle: String? = nil
    ) {
        self.word = word
        self.reading = reading
        self.meaning = meaning
        self.language = language
        self.tappedAt = tappedAt
        self.sourceTitle = sourceTitle
    }
}

public struct SentencePuzzle: Identifiable, Hashable, Sendable {
    public var id: String { articleID.uuidString + "|" + sentenceID.uuidString }
    public var sentenceID: UUID
    public var articleID: UUID
    public var articleTitle: String
    public var text: String
    public var reading: String
    public var meaning: String
    public var tokens: [String]
    public var language: ContentLanguage

    public init(
        sentenceID: UUID,
        articleID: UUID,
        articleTitle: String,
        text: String,
        reading: String,
        meaning: String,
        tokens: [String],
        language: ContentLanguage
    ) {
        self.sentenceID = sentenceID
        self.articleID = articleID
        self.articleTitle = articleTitle
        self.text = text
        self.reading = reading
        self.meaning = meaning
        self.tokens = tokens
        self.language = language
    }
}

// MARK: - Content adapter

/// Turns things the reader already met into game material.
/// Nothing new is collected for the games: known characters, tapped words and
/// sentences from opened stories are the whole inventory.
public struct GameContent: Sendable {
    public static let kanaBoardLimit = 6
    public static let wordBoardLimit = 5
    public static let katakanaMixThreshold = 10
    public static let sentencePuzzleLimit = 40
    public static let kanaPathMinimum = 8
    public static let hiddenFindLimit = 12
    public static let hiddenFindMinimumKana = 3
    public static let hiddenFindMinimumWords = 2
    public static let wordChainMinimum = 5
    public static let glossaryWordLimit = 300

    public var kanaPairs: [KanaPair]
    public var wordPairs: [WordPair]
    public var sentencePuzzles: [SentencePuzzle]
    public var hiddenFindPuzzles: [HiddenFindPuzzle]
    public var recallPuzzles: [RecallPuzzle]
    public var spotPuzzles: [SpotPuzzle]
    public var preferredLanguage: ContentLanguage

    public init(
        knownCharacters: [KnownCharacter],
        wordTaps: [WordTap],
        articles: [Article],
        openedArticleIDs: Set<UUID>,
        preferredLanguage: ContentLanguage
    ) {
        self.preferredLanguage = preferredLanguage

        let articleByID = Dictionary(uniqueKeysWithValues: articles.map { ($0.id, $0) })

        let known = knownCharacters.filter { KanaScript.of($0.character) != nil }
        let katakanaCount = known.filter { KanaScript.of($0.character) == .katakana }.count
        let mixesKatakana = katakanaCount >= Self.katakanaMixThreshold

        self.kanaPairs = known
            .filter { entry in
                guard let script = KanaScript.of(entry.character) else { return false }
                return script == .hiragana || mixesKatakana
            }
            .sorted { $0.firstSeenAt > $1.firstSeenAt }
            .map { entry in
                KanaPair(
                    character: entry.character,
                    reading: MiniDictionary.kanaLabel(entry.character),
                    script: KanaScript.of(entry.character) ?? .hiragana,
                    sourceTitle: entry.sourceArticleID.flatMap { articleByID[$0]?.title }
                )
            }

        let knownHiragana = Set(
            known
                .filter { KanaScript.of($0.character) == .hiragana }
                .map(\.character)
        )
        self.hiddenFindPuzzles = Self.makeHiddenFindPuzzles(
            articles: articles,
            openedArticleIDs: openedArticleIDs,
            knownKana: knownHiragana
        )

        var seenWords = Set<String>()
        var pairs: [WordPair] = wordTaps
            .sorted { $0.tappedAt > $1.tappedAt }
            .compactMap { tap in
                let word = tap.word.trimmingCharacters(in: .whitespacesAndNewlines)
                let meaning = tap.meaning.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !word.isEmpty, !meaning.isEmpty else { return nil }
                let key = tap.language.rawValue + "|" + word
                guard seenWords.insert(key).inserted else { return nil }
                return WordPair(
                    word: word,
                    reading: tap.reading,
                    meaning: meaning,
                    language: tap.language,
                    tappedAt: tap.tappedAt,
                    sourceTitle: articleByID[tap.articleID]?.title
                )
            }

        // Glossary entries in stories the reader opened are already "words seen".
        // Without this, the word games stay locked for readers who never tapped.
        for article in articles
            .filter({ openedArticleIDs.contains($0.id) })
            .sorted(by: { $0.fetchedAt > $1.fetchedAt }) {
            guard pairs.count < Self.glossaryWordLimit else { break }
            for sentence in article.sentences {
                guard pairs.count < Self.glossaryWordLimit else { break }
                for entry in sentence.glossary {
                    let word = entry.term.trimmingCharacters(in: .whitespacesAndNewlines)
                    let meaning = entry.meaning.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !word.isEmpty, !meaning.isEmpty else { continue }
                    let key = article.language.rawValue + "|" + word
                    guard seenWords.insert(key).inserted else { continue }
                    let reading = sentence.tokens.first { $0.surface == word }?.reading ?? ""
                    pairs.append(
                        WordPair(
                            word: word,
                            reading: reading,
                            meaning: meaning,
                            language: article.language,
                            tappedAt: article.fetchedAt,
                            sourceTitle: article.title
                        )
                    )
                }
            }
        }
        self.wordPairs = pairs

        var seenSentences = Set<String>()
        var puzzles: [SentencePuzzle] = []
        for article in articles where openedArticleIDs.contains(article.id) {
            for sentence in article.sentences {
                var tokens = sentence.tokens.map(\.surface).filter {
                    !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                }
                if tokens.isEmpty {
                    tokens = FuriganaEngine.tokenize(sentence.text, language: article.language)
                        .map(\.surface)
                        .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
                }
                guard (3...8).contains(tokens.count) else { continue }
                let key = sentence.text
                    .replacingOccurrences(of: " ", with: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                guard !key.isEmpty, seenSentences.insert(key).inserted else { continue }
                puzzles.append(
                    SentencePuzzle(
                        sentenceID: sentence.id,
                        articleID: article.id,
                        articleTitle: article.title,
                        text: sentence.text,
                        reading: sentence.reading,
                        meaning: sentence.meaning,
                        tokens: tokens,
                        language: article.language
                    )
                )
                if puzzles.count >= Self.sentencePuzzleLimit { break }
            }
            if puzzles.count >= Self.sentencePuzzleLimit { break }
        }
        self.sentencePuzzles = puzzles
        self.recallPuzzles = RecallGenerator.puzzles(
            articles: articles,
            openedArticleIDs: openedArticleIDs
        )
        self.spotPuzzles = SpotGenerator.puzzles(
            articles: articles,
            openedArticleIDs: openedArticleIDs
        )
    }

    // MARK: Words

    public func wordPairs(for language: ContentLanguage) -> [WordPair] {
        wordPairs.filter { $0.language == language }
    }

    /// The language with the most tapped words. Ties go to the reader's
    /// currently selected language. `nil` when neither language has 3 words.
    public func wordLanguage() -> ContentLanguage? {
        let japanese = wordPairs(for: .japanese).count
        let english = wordPairs(for: .english).count
        if japanese < 3, english < 3 { return nil }
        if japanese == english { return preferredLanguage }
        return japanese > english ? .japanese : .english
    }

    /// Word chain needs more than a few words, and the pool must actually
    /// contain a chain of three or more.
    public func wordChainLanguage() -> ContentLanguage? {
        let japanese = wordPairs(for: .japanese)
        let english = wordPairs(for: .english)
        let japaneseOK = japanese.count >= Self.wordChainMinimum
            && WordChainSession.hasChain(words: japanese)
        let englishOK = english.count >= Self.wordChainMinimum
            && WordChainSession.hasChain(words: english)
        if japaneseOK, englishOK {
            if japanese.count == english.count { return preferredLanguage }
            return japanese.count > english.count ? .japanese : .english
        }
        if japaneseOK { return .japanese }
        if englishOK { return .english }
        return nil
    }

    public var kanaPathKana: [String] {
        kanaPairs.map(\.character).filter { KanaSoundMap.isPlayable($0) }
    }

    /// Kana that can be read aloud without two choices sounding identical.
    /// ん and small kana are left out because they do not stand alone.
    public var kanaListenPairs: [KanaPair] {
        var seenReadings = Set<String>()
        return kanaPairs.filter { pair in
            guard KanaSoundMap.isPlayable(pair.character) else { return false }
            return !pair.reading.isEmpty && seenReadings.insert(pair.reading).inserted
        }
    }

    /// One kana per distinct sound, used by the 5×5 listening bingo.
    public var kanaBingoKana: [String] {
        kanaListenPairs.map(\.character)
    }

    /// Memory pairs. Japanese leads with kana ↔ reading because the reader has
    /// already met those characters; English leads with word ↔ meaning. A
    /// curated board can supply its own theme words instead.
    public var memoryPairs: [MemoryPair] {
        if preferredLanguage.usesCharacterCoverage {
            let kana = kanaListenPairs
            if kana.count >= MemoryGenerator.minimumPairs {
                return kana.map { MemoryPair(term: $0.character, answer: $0.reading) }
            }
        }
        let language = wordLanguage() ?? preferredLanguage
        var seen = Set<String>()
        return wordPairs(for: language).compactMap { pair in
            guard !pair.meaning.isEmpty, seen.insert(pair.word).inserted else { return nil }
            return MemoryPair(term: pair.word, answer: pair.meaning, hint: pair.reading)
        }
    }

    // MARK: Availability

    public func availability(for mode: GameMode) -> GameAvailability {
        switch mode {
        case .kanaMatch:
            let count = kanaPairs.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: min(Self.kanaBoardLimit, count),
                isAvailable: count >= 3,
                language: .japanese
            )
        case .wordMatch:
            let language = wordLanguage()
            let count = language.map { wordPairs(for: $0).count } ?? 0
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: min(Self.wordBoardLimit, count),
                isAvailable: count >= 3,
                language: language
            )
        case .sentenceScramble:
            let count = sentencePuzzles.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: 1,
                isAvailable: count >= 1,
                language: nil
            )
        case .kanaPath:
            let count = kanaPathKana.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: KanaPathGenerator.defaultPathLength,
                isAvailable: count >= Self.kanaPathMinimum,
                language: .japanese
            )
        case .hiddenFind:
            let count = hiddenFindPuzzles.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: 1,
                isAvailable: count >= 1,
                language: nil
            )
        case .sentenceWorkshop:
            let count = sentencePuzzles.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: 1,
                isAvailable: count >= 1,
                language: nil
            )
        case .wordChain:
            let language = wordChainLanguage()
            let count = language.map { wordPairs(for: $0).count } ?? 0
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: count,
                isAvailable: language != nil,
                language: language
            )
        case .kanaListen:
            let count = kanaListenPairs.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: KanaListenGenerator.choiceCount,
                isAvailable: count >= KanaListenGenerator.minimumKana,
                language: .japanese
            )
        case .sentenceRecall:
            let count = recallPuzzles.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: 1,
                isAvailable: count >= 1,
                language: nil
            )
        case .spotDiff:
            let count = spotPuzzles.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: 1,
                isAvailable: count >= 1,
                language: .japanese
            )
        case .memory:
            let count = memoryPairs.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: min(MemoryGenerator.pairLimit, count),
                isAvailable: count >= MemoryGenerator.minimumPairs,
                language: preferredLanguage
            )
        case .kanaBingo:
            let count = kanaBingoKana.count
            return GameAvailability(
                mode: mode,
                materialCount: count,
                pairCount: KanaBingoGenerator.minimumKana,
                isAvailable: count >= KanaBingoGenerator.minimumKana,
                language: .japanese
            )
        }
    }

    public var availableModes: [GameMode] {
        GameMode.allCases.filter { availability(for: $0).isAvailable }
    }

    /// New games first, then the original three. Each visit advances to the
    /// next available mode so the card does not keep recommending the same
    /// board. Material counts still decide what is available, not what leads.
    public func recommendedMode(lastPlayed: GameMode? = nil) -> GameMode? {
        let available = availableModes
        guard !available.isEmpty else { return nil }
        let order = Self.recommendationOrder.filter { available.contains($0) }
        guard !order.isEmpty else { return available.first }
        guard order.count > 1,
              let lastPlayed,
              let index = order.firstIndex(of: lastPlayed) else {
            return order.first
        }
        return order[(index + 1) % order.count]
    }

    private static let recommendationOrder: [GameMode] = [
        .sentenceRecall, .spotDiff, .memory, .kanaBingo,
        .kanaListen, .kanaPath, .hiddenFind, .sentenceWorkshop, .wordChain,
        .kanaMatch, .wordMatch, .sentenceScramble
    ]

    // MARK: - Hidden find material

    private static func makeHiddenFindPuzzles(
        articles: [Article],
        openedArticleIDs: Set<UUID>,
        knownKana: Set<String>
    ) -> [HiddenFindPuzzle] {
        var puzzles: [HiddenFindPuzzle] = []
        var seenTexts = Set<String>()

        for article in articles where openedArticleIDs.contains(article.id) {
            guard puzzles.count < hiddenFindLimit else { break }
            switch article.language {
            case .japanese:
                for window in passageWindows(article.sentences, maxSentences: 2) {
                    let text = window.map(\.text).joined()
                    guard (20...140).contains(text.count),
                          seenTexts.insert(text).inserted else { continue }

                    var counts: [Character: Int] = [:]
                    for character in text where knownKana.contains(String(character)) {
                        counts[character, default: 0] += 1
                    }
                    guard let best = counts.max(by: { lhs, rhs in
                        if lhs.value == rhs.value { return lhs.key > rhs.key }
                        return lhs.value < rhs.value
                    }), best.value >= hiddenFindMinimumKana else { continue }

                    let target = String(best.key)
                    let cells = HiddenFindCells.build(
                        text: text,
                        language: .japanese,
                        target: target
                    )
                    let occurrence = cells.filter(\.isTarget).count
                    guard occurrence >= hiddenFindMinimumKana else { continue }
                    puzzles.append(
                        HiddenFindPuzzle(
                            articleID: article.id,
                            articleTitle: article.title,
                            text: text,
                            language: .japanese,
                            target: target,
                            targetKind: .kana,
                            targetReading: MiniDictionary.kanaLabel(target),
                            occurrenceCount: occurrence
                        )
                    )
                    break
                }
            case .english:
                for window in passageWindows(article.sentences, maxSentences: 2) {
                    let text = window.map(\.text).joined(separator: " ")
                    guard (30...220).contains(text.count),
                          seenTexts.insert(text).inserted else { continue }

                    var counts: [String: Int] = [:]
                    for word in text.split(whereSeparator: { $0.isWhitespace }) {
                        let normalized = HiddenFindCells.normalizedWord(String(word))
                        guard normalized.count >= 4,
                              !englishStopWords.contains(normalized) else { continue }
                        counts[normalized, default: 0] += 1
                    }
                    guard let best = counts.max(by: { lhs, rhs in
                        if lhs.value == rhs.value { return lhs.key > rhs.key }
                        return lhs.value < rhs.value
                    }), best.value >= hiddenFindMinimumWords else { continue }

                    let target = best.key
                    let cells = HiddenFindCells.build(
                        text: text,
                        language: .english,
                        target: target
                    )
                    let occurrence = cells.filter(\.isTarget).count
                    guard occurrence >= hiddenFindMinimumWords else { continue }
                    puzzles.append(
                        HiddenFindPuzzle(
                            articleID: article.id,
                            articleTitle: article.title,
                            text: text,
                            language: .english,
                            target: target,
                            targetKind: .word,
                            occurrenceCount: occurrence
                        )
                    )
                    break
                }
            }
        }
        return puzzles
    }

    private static func passageWindows(
        _ sentences: [Sentence],
        maxSentences: Int
    ) -> [[Sentence]] {
        guard !sentences.isEmpty, maxSentences > 0 else { return [] }
        var windows: [[Sentence]] = []
        for start in sentences.indices {
            let end = min(sentences.count, start + maxSentences)
            let window = Array(sentences[start..<end])
            if !window.isEmpty { windows.append(window) }
        }
        return windows
    }

    private static let englishStopWords: Set<String> = [
        "the", "and", "that", "this", "with", "from", "have", "were", "they",
        "their", "there", "what", "when", "where", "which", "would", "could",
        "should", "about", "after", "before", "because", "into", "over",
        "under", "just", "like", "than", "then", "them", "these", "those",
        "your", "you", "our", "its", "was", "are", "for", "but", "not", "all",
        "can", "will", "one", "two", "out", "who", "how", "why", "she", "he",
        "his", "her", "had", "has", "did", "does", "been", "being", "too",
        "very", "also", "more", "most", "some", "any", "only", "own", "same",
        "such", "nor", "off", "again", "further", "once", "here", "both",
        "each", "few", "other", "against", "between", "during", "through",
        "above", "below", "of", "in", "is", "as", "at", "by", "be", "do",
        "if", "we", "it", "my", "me", "us", "am", "pm", "mr", "mrs", "ms"
    ]
}
