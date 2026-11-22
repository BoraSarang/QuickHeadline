import XCTest
@testable import QuickHeadlineCore

private struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64 = 1) {
        state = seed &* 2862933555777941757 &+ 3037000493
    }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

final class GameContentTests: XCTestCase {
    // MARK: - Helpers

    private func article(
        id: UUID = UUID(),
        title: String = "테스트 글",
        language: ContentLanguage = .japanese,
        sentences: [Sentence] = []
    ) -> Article {
        Article(
            id: id,
            noteKey: "test-\(id.uuidString)",
            title: title,
            titleReading: "",
            titleMeaning: "",
            author: "작가",
            url: "https://note.com/test/\(id.uuidString)",
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000),
            sentences: sentences,
            category: "에세이",
            language: language
        )
    }

    private func sentence(
        index: Int = 0,
        text: String,
        tokens: [String],
        reading: String = "",
        meaning: String = ""
    ) -> Sentence {
        Sentence(
            index: index,
            text: text,
            reading: reading,
            meaning: meaning,
            tokens: tokens.map { Token(surface: $0, reading: $0) }
        )
    }

    private func known(_ characters: [String], articleID: UUID? = nil) -> [KnownCharacter] {
        characters.enumerated().map { offset, character in
            KnownCharacter(
                character: character,
                firstSeenAt: Date(timeIntervalSince1970: TimeInterval(1_000 + offset)),
                sourceArticleID: articleID
            )
        }
    }

    private func puzzle(tokens: [String], language: ContentLanguage = .english) -> SentencePuzzle {
        SentencePuzzle(
            sentenceID: UUID(),
            articleID: UUID(),
            articleTitle: "테스트 글",
            text: tokens.joined(separator: " "),
            reading: "",
            meaning: "뜻",
            tokens: tokens,
            language: language
        )
    }

    // MARK: - Kana

    func testKanaPairsUseKnownKanaOnlyAndKoreanReadings() {
        let content = GameContent(
            knownCharacters: known(["あ", "ん", "を", "漢", "ア", "イ"]),
            wordTaps: [],
            articles: [],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )

        XCTAssertEqual(Set(content.kanaPairs.map(\.character)), ["あ", "ん", "を"])
        XCTAssertEqual(content.kanaPairs.first { $0.character == "あ" }?.reading, "아")
        XCTAssertEqual(content.kanaPairs.first { $0.character == "ん" }?.reading, "응")
        XCTAssertEqual(content.kanaPairs.first { $0.character == "を" }?.reading, "오")
        XCTAssertTrue(content.kanaPairs.allSatisfy { $0.script == .hiragana })
    }

    func testKatakanaJoinsOnlyAfterTenAreSeen() {
        let nine = known(["ア", "イ", "ウ", "エ", "オ", "カ", "キ", "ク", "ケ"])
        let nineContent = GameContent(
            knownCharacters: nine,
            wordTaps: [],
            articles: [],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )
        XCTAssertTrue(nineContent.kanaPairs.isEmpty)

        let ten = known(["ア", "イ", "ウ", "エ", "オ", "カ", "キ", "ク", "ケ", "コ"])
        let tenContent = GameContent(
            knownCharacters: ten,
            wordTaps: [],
            articles: [],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )
        XCTAssertEqual(tenContent.kanaPairs.count, 10)
        XCTAssertEqual(tenContent.kanaPairs.first?.script, .katakana)
    }

    func testKanaPairKeepsSourceStoryTitle() {
        let source = article(title: "바다의 아침")
        let content = GameContent(
            knownCharacters: known(["あ"], articleID: source.id),
            wordTaps: [],
            articles: [source],
            openedArticleIDs: [source.id],
            preferredLanguage: .japanese
        )
        XCTAssertEqual(content.kanaPairs.first?.sourceTitle, "바다의 아침")
    }

    // MARK: - Words

    func testWordPairsDeduplicateAndSkipEmptyMeanings() {
        let articleID = UUID()
        let taps = [
            WordTap(word: "静か", reading: "しずか", meaning: "조용한", articleID: articleID, tappedAt: Date(timeIntervalSince1970: 10)),
            WordTap(word: "静か", reading: "しずか", meaning: "고요한", articleID: articleID, tappedAt: Date(timeIntervalSince1970: 20)),
            WordTap(word: "空", reading: "そら", meaning: "  ", articleID: articleID, tappedAt: Date(timeIntervalSince1970: 30)),
            WordTap(word: "quiet", reading: "quiet", meaning: "조용한", articleID: articleID, tappedAt: Date(timeIntervalSince1970: 40), language: .english)
        ]
        let content = GameContent(
            knownCharacters: [],
            wordTaps: taps,
            articles: [],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )

        XCTAssertEqual(content.wordPairs.count, 2)
        XCTAssertEqual(content.wordPairs.first { $0.word == "静か" }?.meaning, "고요한")
        XCTAssertEqual(content.wordPairs.first { $0.word == "quiet" }?.language, .english)
        XCTAssertNil(content.wordLanguage())
    }

    func testWordLanguagePicksTheRicherLanguage() {
        let articleID = UUID()
        var taps: [WordTap] = []
        for (offset, word) in ["静か", "空", "海", "本"].enumerated() {
            taps.append(
                WordTap(
                    word: word,
                    reading: word,
                    meaning: "뜻\(offset)",
                    articleID: articleID,
                    tappedAt: Date(timeIntervalSince1970: TimeInterval(offset))
                )
            )
        }
        taps.append(
            WordTap(
                word: "quiet",
                reading: "quiet",
                meaning: "조용한",
                articleID: articleID,
                tappedAt: Date(timeIntervalSince1970: 100),
                language: .english
            )
        )

        let content = GameContent(
            knownCharacters: [],
            wordTaps: taps,
            articles: [],
            openedArticleIDs: [],
            preferredLanguage: .english
        )
        XCTAssertEqual(content.wordLanguage(), .japanese)
        XCTAssertEqual(content.wordPairs(for: .japanese).count, 4)
    }

    // MARK: - Sentences

    func testSentencePuzzlesComeOnlyFromOpenedStories() {
        let opened = article(
            title: "연 글",
            sentences: [
                sentence(index: 0, text: "오늘은 바다를 봤다", tokens: ["오늘은", "바다를", "봤다"]),
                sentence(index: 1, text: "짧다", tokens: ["짧다"]),
                sentence(index: 2, text: "너무 길다", tokens: ["1", "2", "3", "4", "5", "6", "7", "8", "9"])
            ]
        )
        let closed = article(
            title: "안 연 글",
            sentences: [sentence(text: "안 연 글의 문장", tokens: ["안", "연", "글의", "문장"])]
        )

        let content = GameContent(
            knownCharacters: [],
            wordTaps: [],
            articles: [opened, closed],
            openedArticleIDs: [opened.id],
            preferredLanguage: .japanese
        )

        XCTAssertEqual(content.sentencePuzzles.count, 1)
        XCTAssertEqual(content.sentencePuzzles.first?.articleTitle, "연 글")
        XCTAssertEqual(content.sentencePuzzles.first?.tokens, ["오늘은", "바다를", "봤다"])
    }

    func testSentencePuzzleFallsBackToTokenizer() {
        let opened = article(
            language: .english,
            sentences: [sentence(text: "I read a book today.", tokens: [])]
        )
        let content = GameContent(
            knownCharacters: [],
            wordTaps: [],
            articles: [opened],
            openedArticleIDs: [opened.id],
            preferredLanguage: .english
        )

        XCTAssertEqual(content.sentencePuzzles.count, 1)
        XCTAssertEqual(content.sentencePuzzles.first?.tokens, ["I", "read", "a", "book", "today"])
    }

    // MARK: - Availability

    func testAvailabilityAndRecommendation() {
        let opened = article(
            sentences: [
                sentence(text: "하나 둘 셋", tokens: ["하나", "둘", "셋"]),
                sentence(index: 1, text: "넷 다섯 여섯", tokens: ["넷", "다섯", "여섯"]),
                sentence(index: 2, text: "일곱 여덟 아홉", tokens: ["일곱", "여덟", "아홉"])
            ]
        )
        let taps = ["静か", "空", "海", "本", "朝"].enumerated().map { offset, word in
            WordTap(
                word: word,
                reading: word,
                meaning: "뜻\(offset)",
                articleID: opened.id,
                tappedAt: Date(timeIntervalSince1970: TimeInterval(offset))
            )
        }

        let content = GameContent(
            knownCharacters: known(["あ", "い", "う", "え", "お"]),
            wordTaps: taps,
            articles: [opened],
            openedArticleIDs: [opened.id],
            preferredLanguage: .japanese
        )

        XCTAssertEqual(content.availability(for: .kanaMatch).pairCount, 5)
        XCTAssertEqual(content.availability(for: .wordMatch).pairCount, 5)
        XCTAssertTrue(content.availability(for: .sentenceScramble).isAvailable)
        XCTAssertFalse(content.availability(for: .kanaPath).isAvailable)
        XCTAssertFalse(content.availability(for: .hiddenFind).isAvailable)
        XCTAssertTrue(content.availability(for: .sentenceWorkshop).isAvailable)
        XCTAssertFalse(content.availability(for: .wordChain).isAvailable)
        XCTAssertTrue(content.availability(for: .memory).isAvailable)
        XCTAssertFalse(content.availability(for: .kanaBingo).isAvailable)
        XCTAssertEqual(
            Set(content.availableModes),
            [.kanaMatch, .wordMatch, .sentenceScramble, .sentenceWorkshop, .memory]
        )
        XCTAssertEqual(content.recommendedMode(), .memory)
        XCTAssertEqual(content.recommendedMode(lastPlayed: .memory), .sentenceWorkshop)

        let empty = GameContent(
            knownCharacters: [],
            wordTaps: [],
            articles: [],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )
        XCTAssertNil(empty.recommendedMode())
        XCTAssertTrue(empty.availableModes.isEmpty)
    }

    func testEnglishReaderGetsOnlyLanguageNeutralGames() {
        let opened = article(
            language: .english,
            sentences: [
                sentence(text: "I read a book today.", tokens: ["I", "read", "a", "book", "today"])
            ]
        )
        let taps = ["quiet", "ocean", "morning"].enumerated().map { offset, word in
            WordTap(
                word: word,
                reading: word,
                meaning: "뜻\(offset)",
                articleID: opened.id,
                tappedAt: Date(timeIntervalSince1970: TimeInterval(offset)),
                language: .english
            )
        }
        let content = GameContent(
            knownCharacters: [],
            wordTaps: taps,
            articles: [opened],
            openedArticleIDs: [opened.id],
            preferredLanguage: .english
        )

        XCTAssertFalse(content.availability(for: .kanaMatch).isAvailable)
        XCTAssertFalse(content.availability(for: .kanaPath).isAvailable)
        XCTAssertFalse(content.availability(for: .kanaListen).isAvailable)
        XCTAssertTrue(content.availability(for: .wordMatch).isAvailable)
        XCTAssertTrue(content.availability(for: .sentenceScramble).isAvailable)
        XCTAssertTrue(content.availability(for: .sentenceWorkshop).isAvailable)
        XCTAssertFalse(content.availableModes.contains(.kanaMatch))
        XCTAssertFalse(content.availableModes.contains(.kanaListen))
    }

    func testTwoKanaAreNotEnough() {
        let content = GameContent(
            knownCharacters: known(["あ", "い"]),
            wordTaps: [],
            articles: [],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )
        XCTAssertFalse(content.availability(for: .kanaMatch).isAvailable)
    }

    // MARK: - Match session

    func testMatchSessionDealsAndCompletesEveryPair() {
        let pairs = (0..<8).map { MatchPair(id: "p\($0)", term: "t\($0)", answer: "a\($0)") }
        var rng = SeededGenerator(seed: 7)
        var session = MatchSession(pairs: pairs, limit: 6, using: &rng)

        XCTAssertEqual(session.cards.count, 12)
        XCTAssertEqual(session.pairs.count, 6)
        XCTAssertEqual(Set(session.cards.map(\.pairID)).count, 6)
        for pairID in Set(session.cards.map(\.pairID)) {
            XCTAssertEqual(session.cards.filter { $0.pairID == pairID }.count, 2)
        }
        XCTAssertFalse(session.isComplete)

        for pair in session.pairs {
            let term = session.cards.first { $0.pairID == pair.id && $0.face == .term }!
            let answer = session.cards.first { $0.pairID == pair.id && $0.face == .answer }!
            XCTAssertEqual(session.choose(term.id), .selected)
            XCTAssertEqual(session.choose(answer.id), .matched(pairID: pair.id))
        }

        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(session.mistakes, 0)
        XCTAssertNil(session.selectedCardID)
    }

    func testMatchSessionMismatchAndDeselect() {
        let pairs = [
            MatchPair(id: "a", term: "A", answer: "a"),
            MatchPair(id: "b", term: "B", answer: "b"),
            MatchPair(id: "c", term: "C", answer: "c")
        ]
        var rng = SeededGenerator(seed: 11)
        var session = MatchSession(pairs: pairs, limit: 3, using: &rng)

        let first = session.cards.first { $0.pairID == "a" && $0.face == .term }!
        let second = session.cards.first { $0.pairID == "b" && $0.face == .term }!

        XCTAssertEqual(session.choose(first.id), .selected)
        XCTAssertEqual(session.choose(first.id), .deselected)
        XCTAssertNil(session.selectedCardID)

        XCTAssertEqual(session.choose(first.id), .selected)
        XCTAssertEqual(session.choose(second.id), .mismatch(firstID: first.id, secondID: second.id))
        XCTAssertEqual(session.mistakes, 1)
        XCTAssertNil(session.selectedCardID)
    }

    func testMatchSessionIgnoresMatchedCards() {
        let pairs = [
            MatchPair(id: "a", term: "A", answer: "a"),
            MatchPair(id: "b", term: "B", answer: "b"),
            MatchPair(id: "c", term: "C", answer: "c")
        ]
        var rng = SeededGenerator(seed: 3)
        var session = MatchSession(pairs: pairs, limit: 3, using: &rng)
        let term = session.cards.first { $0.pairID == "a" && $0.face == .term }!
        let answer = session.cards.first { $0.pairID == "a" && $0.face == .answer }!
        _ = session.choose(term.id)
        _ = session.choose(answer.id)

        XCTAssertEqual(session.choose(term.id), .ignored)
        XCTAssertEqual(session.choose(answer.id), .ignored)
        XCTAssertTrue(session.isMatched(term))
    }

    // MARK: - Scramble session

    func testScrambleSessionChecksOriginalOrder() {
        let sentence = puzzle(tokens: ["I", "read", "a", "book"])
        var rng = SeededGenerator(seed: 21)
        var session = ScrambleSession(puzzle: sentence, using: &rng)

        XCTAssertEqual(session.pool.count, 4)
        XCTAssertTrue(session.placed.isEmpty)
        XCTAssertFalse(session.isComplete)

        for index in 0..<4 {
            let tile = session.pool.first { $0.originalIndex == index }!
            session.take(tile.id)
        }

        XCTAssertTrue(session.isComplete)
        XCTAssertTrue(session.isCorrect)
        XCTAssertTrue(session.check())
        XCTAssertEqual(session.placedText, "I read a book")
    }

    func testScrambleSessionWrongOrderAndReturn() {
        let sentence = puzzle(tokens: ["I", "read", "a", "book"])
        var rng = SeededGenerator(seed: 22)
        var session = ScrambleSession(puzzle: sentence, using: &rng)

        for index in [0, 2, 1, 3] {
            let tile = session.pool.first { $0.originalIndex == index }!
            session.take(tile.id)
        }

        XCTAssertFalse(session.check())
        XCTAssertTrue(session.checked)

        let second = session.placed.first { $0.originalIndex == 2 }!
        session.returnTile(second.id)
        XCTAssertFalse(session.checked)
        XCTAssertEqual(session.placed.count, 3)
        XCTAssertEqual(session.pool.count, 1)
    }

    func testScrambleReshuffleReturnsEveryTileAndIsNeverSolved() {
        let sentence = puzzle(tokens: ["I", "read", "a", "book"])
        for seed in UInt64(1)...UInt64(20) {
            var rng = SeededGenerator(seed: seed)
            var session = ScrambleSession(puzzle: sentence, using: &rng)
            XCTAssertNotEqual(session.pool.map(\.originalIndex), [0, 1, 2, 3])

            for tile in session.pool {
                session.take(tile.id)
            }
            session.reshuffle(using: &rng)
            XCTAssertTrue(session.placed.isEmpty)
            XCTAssertEqual(session.pool.count, 4)
            XCTAssertFalse(session.checked)
            XCTAssertNotEqual(session.pool.map(\.originalIndex), [0, 1, 2, 3])
        }
    }
}
