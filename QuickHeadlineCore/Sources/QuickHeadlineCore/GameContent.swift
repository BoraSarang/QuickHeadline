import Foundation

// MARK: - Game modes

public enum GameMode: String, CaseIterable, Codable, Sendable, Identifiable {
    case kanaMatch
    case wordMatch
    case sentenceScramble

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

    public var kanaPairs: [KanaPair]
    public var wordPairs: [WordPair]
    public var sentencePuzzles: [SentencePuzzle]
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

        var seenWords = Set<String>()
        self.wordPairs = wordTaps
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
        }
    }

    public var availableModes: [GameMode] {
        GameMode.allCases.filter { availability(for: $0).isAvailable }
    }

    /// Most plentiful material wins; if that is what was played last time,
    /// the next mode takes the card so "한 판" does not repeat itself.
    public func recommendedMode(lastPlayed: GameMode? = nil) -> GameMode? {
        let available = availableModes
        guard !available.isEmpty else { return nil }
        let sorted = available.sorted { lhs, rhs in
            let left = availability(for: lhs).materialCount
            let right = availability(for: rhs).materialCount
            if left == right { return lhs.rawValue < rhs.rawValue }
            return left > right
        }
        if available.count > 1, let lastPlayed, sorted.first == lastPlayed {
            return sorted[1]
        }
        return sorted.first
    }
}
