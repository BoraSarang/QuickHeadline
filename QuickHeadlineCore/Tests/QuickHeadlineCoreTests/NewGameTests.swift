import XCTest
@testable import QuickHeadlineCore

private struct GameSeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64 = 1) {
        state = seed &* 2862933555777941757 &+ 3037000493
    }

    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state
    }
}

private func japaneseWord(_ word: String, reading: String? = nil) -> WordPair {
    WordPair(
        word: word,
        reading: reading ?? word,
        meaning: "뜻",
        language: .japanese,
        tappedAt: Date(timeIntervalSince1970: 1_700_000_000)
    )
}

private func englishWord(_ word: String) -> WordPair {
    WordPair(
        word: word,
        reading: word,
        meaning: "뜻",
        language: .english,
        tappedAt: Date(timeIntervalSince1970: 1_700_000_000)
    )
}

final class KanaPathGameTests: XCTestCase {
    func testKanaSoundsLinkByVowelOrConsonant() {
        let ka = KanaSoundMap.sound(of: "か")!
        let sa = KanaSoundMap.sound(of: "さ")!
        let ki = KanaSoundMap.sound(of: "き")!
        let a = KanaSoundMap.sound(of: "あ")!
        let i = KanaSoundMap.sound(of: "い")!

        XCTAssertEqual(ka.vowel, "a")
        XCTAssertEqual(ka.consonant, "k")
        XCTAssertTrue(ka.links(to: sa))
        XCTAssertTrue(ka.links(to: ki))
        XCTAssertFalse(a.links(to: i))
        XCTAssertNil(KanaSoundMap.sound(of: "ん"))
        XCTAssertNil(KanaSoundMap.sound(of: "っ"))
        XCTAssertEqual(KanaSoundMap.sound(of: "ア")?.consonant, nil)
        XCTAssertEqual(KanaSoundMap.sound(of: "カ")?.consonant, "k")
    }

    func testGeneratorBuildsAWalkWhereEveryStepLinks() {
        var rng = GameSeededGenerator(seed: 42)
        let puzzle = KanaPathGenerator.make(
            kana: ReadingModel.hiragana,
            using: &rng
        )

        XCTAssertNotNil(puzzle)
        guard let puzzle else { return }
        XCTAssertEqual(puzzle.tiles.count, 20)
        XCTAssertEqual(puzzle.solution.count, KanaPathGenerator.defaultPathLength)
        XCTAssertEqual(puzzle.solution.first, puzzle.startIndex)
        XCTAssertEqual(puzzle.solution.last, puzzle.goalIndex)
        XCTAssertNotEqual(puzzle.startIndex, puzzle.goalIndex)

        for (first, second) in zip(puzzle.solution, puzzle.solution.dropFirst()) {
            XCTAssertTrue(puzzle.neighbors(of: first).contains(second))
            XCTAssertTrue(puzzle.canLink(first, second))
        }
    }

    func testSessionWalksTheSolutionAndUndoes() {
        var rng = GameSeededGenerator(seed: 7)
        let puzzle = KanaPathGenerator.make(kana: ReadingModel.hiragana, using: &rng)!
        var session = KanaPathSession(puzzle: puzzle)

        XCTAssertEqual(session.validNextIndices, [puzzle.startIndex])
        XCTAssertEqual(session.tap(puzzle.goalIndex), .notStart(index: puzzle.goalIndex))
        XCTAssertEqual(session.tap(puzzle.startIndex), .started)

        for (offset, index) in puzzle.solution.dropFirst().enumerated() {
            let expected: KanaPathOutcome = offset == puzzle.solution.count - 2
                ? .completed(index: index)
                : .stepped(index: index)
            XCTAssertEqual(session.tap(index), expected)
        }
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(session.path, puzzle.solution)

        var again = KanaPathSession(puzzle: puzzle)
        _ = again.tap(puzzle.startIndex)
        let second = puzzle.solution[1]
        _ = again.tap(second)
        XCTAssertEqual(again.tap(puzzle.startIndex), .undone(index: nil))
        XCTAssertEqual(again.path, [puzzle.startIndex])
        XCTAssertEqual(again.tap(puzzle.startIndex), .undone(index: nil))
        XCTAssertTrue(again.path.isEmpty)
    }

    func testSessionRejectsNonAdjacentAndDifferentSounds() {
        var rng = GameSeededGenerator(seed: 3)
        let puzzle = KanaPathGenerator.make(kana: ReadingModel.hiragana, using: &rng)!
        var session = KanaPathSession(puzzle: puzzle)
        _ = session.tap(puzzle.startIndex)

        let nonNeighbor = puzzle.tiles.indices.first {
            $0 != puzzle.startIndex && !puzzle.neighbors(of: puzzle.startIndex).contains($0)
        }!
        XCTAssertEqual(session.tap(nonNeighbor), .notAdjacent(index: nonNeighbor))

        let badNeighbor = puzzle.neighbors(of: puzzle.startIndex).first {
            !puzzle.canLink(puzzle.startIndex, $0)
        }
        if let badNeighbor {
            XCTAssertEqual(session.tap(badNeighbor), .noLink(index: badNeighbor))
        }
    }

    func testGeneratorNeedsEnoughPlayableKana() {
        var rng = GameSeededGenerator(seed: 1)
        XCTAssertNil(
            KanaPathGenerator.make(kana: ["あ", "い", "う", "え", "お", "か", "き"], using: &rng)
        )
    }
}

final class HiddenFindGameTests: XCTestCase {
    func testJapaneseCellsFindEveryOccurrence() {
        let puzzle = HiddenFindPuzzle(
            articleID: UUID(),
            articleTitle: "테스트",
            text: "あいあうあ",
            language: .japanese,
            target: "あ",
            targetKind: .kana,
            targetReading: "아",
            occurrenceCount: 3
        )
        var session = HiddenFindSession(puzzle: puzzle)

        XCTAssertEqual(session.targetCount, 3)
        XCTAssertEqual(session.tap(0), .found(index: 0))
        XCTAssertEqual(session.tap(1), .wrong(index: 1))
        XCTAssertEqual(session.tap(0), .alreadyFound(index: 0))
        XCTAssertEqual(session.tap(2), .found(index: 2))
        XCTAssertEqual(session.tap(4), .found(index: 4))
        XCTAssertTrue(session.isComplete)
    }

    func testEnglishCellsIgnoreSurroundingPunctuation() {
        let puzzle = HiddenFindPuzzle(
            articleID: UUID(),
            articleTitle: "Test",
            text: "The book is a book.",
            language: .english,
            target: "book",
            targetKind: .word,
            occurrenceCount: 2
        )
        let session = HiddenFindSession(puzzle: puzzle)
        let targets = session.cells.filter(\.isTarget).map(\.id)

        XCTAssertEqual(targets.count, 2)
        XCTAssertEqual(session.cells[targets[1]].text, "book.")
        XCTAssertEqual(HiddenFindCells.normalizedWord("book."), "book")
    }

    func testContentBuildsHiddenFindFromOpenedStory() {
        let articleID = UUID()
        let text = String(repeating: "あ", count: 25)
        let article = Article(
            id: articleID,
            noteKey: "find",
            title: "숨은 글",
            titleReading: "",
            titleMeaning: "",
            author: "작가",
            url: "https://note.com/test/find",
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000),
            sentences: [
                Sentence(index: 0, text: text, reading: "", meaning: "")
            ],
            category: "에세이"
        )
        let content = GameContent(
            knownCharacters: [
                KnownCharacter(
                    character: "あ",
                    firstSeenAt: Date(timeIntervalSince1970: 1_700_000_000)
                )
            ],
            wordTaps: [],
            articles: [article],
            openedArticleIDs: [articleID],
            preferredLanguage: .japanese
        )

        XCTAssertEqual(content.hiddenFindPuzzles.count, 1)
        XCTAssertEqual(content.hiddenFindPuzzles.first?.target, "あ")
        XCTAssertEqual(content.hiddenFindPuzzles.first?.targetKind, .kana)
        XCTAssertGreaterThanOrEqual(content.hiddenFindPuzzles.first?.occurrenceCount ?? 0, 3)
        XCTAssertTrue(content.availability(for: .hiddenFind).isAvailable)
    }
}

final class SentenceVariantsTests: XCTestCase {
    func testJapaneseTimeWordMayMoveToTheFront() {
        let orders = SentenceVariants.acceptedOrders(
            tokens: ["私は", "今日", "本を", "読んだ"],
            language: .japanese
        )
        XCTAssertTrue(orders.contains([0, 1, 2, 3]))
        XCTAssertTrue(orders.contains([1, 0, 2, 3]))
    }

    func testEnglishTimeAdverbMayMoveToEitherEnd() {
        let leading = SentenceVariants.acceptedOrders(
            tokens: ["Today", "I", "read", "a", "book"],
            language: .english
        )
        XCTAssertTrue(leading.contains([1, 2, 3, 4, 0]))

        let trailing = SentenceVariants.acceptedOrders(
            tokens: ["I", "read", "a", "book", "today"],
            language: .english
        )
        XCTAssertTrue(trailing.contains([4, 0, 1, 2, 3]))
    }

    func testOrdinarySentenceKeepsOnlyTheOriginalOrder() {
        let orders = SentenceVariants.acceptedOrders(
            tokens: ["I", "read", "a", "book"],
            language: .english
        )
        XCTAssertEqual(orders, [[0, 1, 2, 3]])
    }

    func testScrambleSessionAcceptsAWorkshopVariant() {
        let puzzle = SentencePuzzle(
            sentenceID: UUID(),
            articleID: UUID(),
            articleTitle: "테스트",
            text: "私は今日、本を読んだ",
            reading: "",
            meaning: "",
            tokens: ["私は", "今日", "本を", "読んだ"],
            language: .japanese
        )
        let accepted = SentenceVariants.acceptedOrders(
            tokens: puzzle.tokens,
            language: .japanese
        )
        var rng = GameSeededGenerator(seed: 9)
        var session = ScrambleSession(
            puzzle: puzzle,
            acceptedOrders: accepted,
            using: &rng
        )

        for index in [1, 0, 2, 3] {
            let tile = session.pool.first { $0.originalIndex == index }!
            session.take(tile.id)
        }
        XCTAssertTrue(session.check())
        XCTAssertTrue(session.isCorrect)
    }
}

final class KanaListenGameTests: XCTestCase {
    private func pair(_ character: String) -> KanaPair {
        KanaPair(
            character: character,
            reading: MiniDictionary.kanaLabel(character),
            script: KanaScript.of(character) ?? .hiragana
        )
    }

    func testGeneratorBuildsSixDistinctChoicesAroundOneTarget() {
        let pairs = ["あ", "い", "う", "え", "お", "か", "き", "く"].map(pair)
        var rng = GameSeededGenerator(seed: 5)
        let puzzle = KanaListenGenerator.make(pairs: pairs, using: &rng)

        XCTAssertNotNil(puzzle)
        guard let puzzle else { return }
        XCTAssertEqual(puzzle.choices.count, KanaListenGenerator.choiceCount)
        XCTAssertEqual(Set(puzzle.choices).count, puzzle.choices.count)
        XCTAssertTrue(puzzle.choices.contains(puzzle.target))
        XCTAssertEqual(puzzle.reading, MiniDictionary.kanaLabel(puzzle.target))
        XCTAssertEqual(puzzle.spokenText, "\(puzzle.target)。\(puzzle.target)。")
    }

    func testGeneratorLeavesOutHomophonesAndNeedsSixSounds() {
        // お and を share the same Korean reading and the same sound.
        let homophones = ["あ", "い", "う", "え", "お", "を"].map(pair)
        var rng = GameSeededGenerator(seed: 6)
        XCTAssertNil(KanaListenGenerator.make(pairs: homophones, using: &rng))

        let five = ["あ", "い", "う", "え", "お"].map(pair)
        XCTAssertNil(KanaListenGenerator.make(pairs: five, using: &rng))
    }

    func testSessionRejectsWrongChoicesWithoutEndingTheRound() {
        let puzzle = KanaListenPuzzle(
            target: "か",
            choices: ["か", "さ", "た", "な", "は", "ま"],
            reading: "카"
        )
        var session = KanaListenSession(puzzle: puzzle)

        XCTAssertEqual(session.tap("さ"), .wrong(choice: "さ"))
        XCTAssertFalse(session.isComplete)
        XCTAssertEqual(session.remainingChoices.count, 5)
        XCTAssertEqual(session.tap("さ"), .wrong(choice: "さ"))
        XCTAssertEqual(session.tap("zz"), .ignored)
        XCTAssertEqual(session.tap("か"), .correct(choice: "か"))
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(session.tap("た"), .ignored)
    }

    func testContentOpensListeningOnlyWithSixDistinctSounds() {
        let six = GameContent(
            knownCharacters: ["あ", "い", "う", "え", "お", "か"].map {
                KnownCharacter(character: $0, firstSeenAt: Date(timeIntervalSince1970: 1_700_000_000))
            },
            wordTaps: [],
            articles: [],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )
        XCTAssertEqual(six.kanaListenPairs.count, 6)
        XCTAssertTrue(six.availability(for: .kanaListen).isAvailable)

        let homophones = GameContent(
            knownCharacters: ["あ", "い", "う", "え", "お", "を"].map {
                KnownCharacter(character: $0, firstSeenAt: Date(timeIntervalSince1970: 1_700_000_000))
            },
            wordTaps: [],
            articles: [],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )
        XCTAssertEqual(homophones.kanaListenPairs.count, 5)
        XCTAssertFalse(homophones.availability(for: .kanaListen).isAvailable)
    }
}

final class WordChainGameTests: XCTestCase {
    private var japaneseChain: [WordPair] {
        [
            japaneseWord("かさ", reading: "かさ"),
            japaneseWord("さかな", reading: "さかな"),
            japaneseWord("なつ", reading: "なつ"),
            japaneseWord("つき", reading: "つき"),
            japaneseWord("きく", reading: "きく")
        ]
    }

    func testSoundUnitsUseTheReading() {
        let word = japaneseWord("空", reading: "そら")
        XCTAssertEqual(WordChainSound.firstUnit(of: word), "そ")
        XCTAssertEqual(WordChainSound.lastUnit(of: word), "ら")

        let coffee = japaneseWord("コーヒー", reading: "こーひー")
        XCTAssertEqual(WordChainSound.lastUnit(of: coffee), "い")

        let katakana = japaneseWord("カサ", reading: "カサ")
        XCTAssertEqual(WordChainSound.firstUnit(of: katakana), "か")
        XCTAssertEqual(WordChainSound.lastUnit(of: katakana), "さ")
    }

    func testChainEndsOnN() {
        let word = japaneseWord("ほん", reading: "ほん")
        XCTAssertEqual(WordChainSound.lastUnit(of: word), "ん")
        XCTAssertTrue(WordChainSound.isTerminal("ん", language: .japanese))
        XCTAssertFalse(WordChainSound.isTerminal("ん", language: .english))
    }

    func testSessionLinksUntilThePoolRunsOut() {
        let words = japaneseChain
        XCTAssertTrue(WordChainSession.hasChain(words: words, minimumLength: 3))
        func id(_ word: String) -> String { words.first { $0.word == word }!.id }

        var session = WordChainSession(words: words, limit: 5, startID: id("かさ"))
        XCTAssertEqual(session.chain.first?.word, "かさ")
        XCTAssertEqual(session.requiredUnit, "さ")

        XCTAssertEqual(session.choose(id("つき")), .wrong(wordID: id("つき")))
        XCTAssertEqual(session.choose(id("さかな")), .linked(wordID: id("さかな")))
        XCTAssertEqual(session.requiredUnit, "な")
        XCTAssertEqual(session.choose(id("なつ")), .linked(wordID: id("なつ")))
        XCTAssertEqual(session.requiredUnit, "つ")
        XCTAssertEqual(session.choose(id("つき")), .linked(wordID: id("つき")))
        XCTAssertEqual(session.requiredUnit, "き")
        XCTAssertEqual(session.choose(id("きく")), .finished(wordID: id("きく")))
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(session.chain.count, 5)
    }

    func testEnglishChainUsesLetters() {
        let words = [
            englishWord("apple"),
            englishWord("elephant"),
            englishWord("tiger"),
            englishWord("rabbit"),
            englishWord("table")
        ]
        func id(_ word: String) -> String { words.first { $0.word == word }!.id }
        XCTAssertTrue(WordChainSession.hasChain(words: words, minimumLength: 3))
        var session = WordChainSession(words: words, limit: 5, startID: id("apple"))
        XCTAssertEqual(session.requiredUnit, "e")
        XCTAssertEqual(session.choose(id("elephant")), .linked(wordID: id("elephant")))
        XCTAssertEqual(session.requiredUnit, "t")
    }

    func testContentUnlocksWordChainOnlyWithAPlayablePool() {
        let articleID = UUID()
        let article = Article(
            id: articleID,
            noteKey: "chain",
            title: "사슬",
            titleReading: "",
            titleMeaning: "",
            author: "작가",
            url: "https://note.com/test/chain",
            publishedAt: Date(timeIntervalSince1970: 1_700_000_000),
            sentences: [],
            category: "에세이"
        )
        let taps = japaneseChain.map { pair in
            WordTap(
                word: pair.word,
                reading: pair.reading,
                meaning: pair.meaning,
                articleID: articleID,
                tappedAt: Date(timeIntervalSince1970: 1_700_000_000)
            )
        }
        let content = GameContent(
            knownCharacters: [],
            wordTaps: taps,
            articles: [article],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )

        XCTAssertEqual(content.wordChainLanguage(), .japanese)
        XCTAssertTrue(content.availability(for: .wordChain).isAvailable)

        let short = GameContent(
            knownCharacters: [],
            wordTaps: Array(taps.prefix(3)),
            articles: [article],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )
        XCTAssertNil(short.wordChainLanguage())
        XCTAssertFalse(short.availability(for: .wordChain).isAvailable)
    }
}
