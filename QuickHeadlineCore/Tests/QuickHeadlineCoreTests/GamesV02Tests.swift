import XCTest
@testable import QuickHeadlineCore

/// GAMES v0.2 stage 1: glossary words as material, the two new boards and the
/// daily rotation.
final class GamesV02Tests: XCTestCase {
    // MARK: - Helpers

    private func article(
        id: UUID = UUID(),
        title: String,
        language: ContentLanguage = .japanese,
        fetchedAt: Date = Date(),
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
            publishedAt: fetchedAt,
            sentences: sentences,
            category: "에세이",
            fetchedAt: fetchedAt,
            language: language
        )
    }

    private func sentence(
        text: String,
        tokens: [(String, String)] = [],
        glossary: [(String, String)] = []
    ) -> Sentence {
        Sentence(
            index: 0,
            text: text,
            reading: "",
            meaning: "뜻",
            tokens: tokens.map { Token(surface: $0.0, reading: $0.1) },
            glossary: glossary.map { GlossaryEntry(term: $0.0, meaning: $0.1) }
        )
    }

    // MARK: - Glossary words

    func testGlossaryWordsCountAsSeenWords() {
        let story = article(
            title: "여행",
            sentences: [
                sentence(
                    text: "旅に出る",
                    tokens: [("旅", "たび")],
                    glossary: [("旅", "여행")]
                )
            ]
        )

        let content = GameContent(
            knownCharacters: [],
            wordTaps: [],
            articles: [story],
            openedArticleIDs: [story.id],
            preferredLanguage: .japanese
        )

        let pair = content.wordPairs.first { $0.word == "旅" }
        XCTAssertEqual(pair?.meaning, "여행")
        XCTAssertEqual(pair?.reading, "たび")
        XCTAssertEqual(pair?.sourceTitle, "여행")
    }

    func testUnopenedStoriesGiveNoGlossaryWords() {
        let story = article(
            title: "안 읽은 글",
            sentences: [sentence(text: "旅に出る", glossary: [("旅", "여행")])]
        )

        let content = GameContent(
            knownCharacters: [],
            wordTaps: [],
            articles: [story],
            openedArticleIDs: [],
            preferredLanguage: .japanese
        )

        XCTAssertTrue(content.wordPairs.isEmpty)
        XCTAssertNil(content.wordLanguage())
    }

    func testTappedWordWinsOverGlossaryDuplicate() {
        let story = article(
            title: "여행",
            sentences: [sentence(text: "旅に出る", glossary: [("旅", "여행")])]
        )
        let tap = WordTap(
            word: "旅",
            reading: "たび",
            meaning: "직접 누른 뜻",
            articleID: story.id,
            tappedAt: Date(timeIntervalSince1970: 2_000),
            language: .japanese
        )

        let content = GameContent(
            knownCharacters: [],
            wordTaps: [tap],
            articles: [story],
            openedArticleIDs: [story.id],
            preferredLanguage: .japanese
        )

        let matches = content.wordPairs.filter { $0.word == "旅" }
        XCTAssertEqual(matches.count, 1)
        XCTAssertEqual(matches.first?.meaning, "직접 누른 뜻")
    }

    // MARK: - Sentence recall

    func testRecallNeedsThreeDistinctTitles() {
        let two = [
            article(title: "첫 글", sentences: [sentence(text: "きょうは あめが ふる")]),
            article(title: "둘째 글", sentences: [sentence(text: "あしたは はれる")])
        ]
        XCTAssertTrue(
            RecallGenerator.puzzles(
                articles: two,
                openedArticleIDs: Set(two.map(\.id))
            ).isEmpty
        )

        let three = two + [article(title: "셋째 글", sentences: [sentence(text: "よるは しずか")])]
        let puzzles = RecallGenerator.puzzles(
            articles: three,
            openedArticleIDs: Set(three.map(\.id)),
            shuffle: { _ in }
        )
        XCTAssertFalse(puzzles.isEmpty)
    }

    func testRecallChoicesContainOneRightTitleWithoutDuplicates() {
        let stories = (1...4).map { index in
            article(title: "글 \(index)", sentences: [sentence(text: "これは だい\(index) の ぶんです")])
        }
        let puzzles = RecallGenerator.puzzles(
            articles: stories,
            openedArticleIDs: Set(stories.map(\.id)),
            shuffle: { $0.shuffle() }
        )

        XCTAssertFalse(puzzles.isEmpty)
        for puzzle in puzzles {
            XCTAssertTrue(puzzle.choices.contains(puzzle.answerTitle))
            XCTAssertEqual(Set(puzzle.choices).count, puzzle.choices.count)
            XCTAssertLessThanOrEqual(puzzle.choices.count, RecallGenerator.choiceCount)
        }
    }

    func testRecallSessionKeepsTryingUntilRightTitle() {
        let puzzle = RecallPuzzle(
            sentenceID: UUID(),
            articleID: UUID(),
            text: "これは ぶんです",
            reading: "",
            meaning: "이것은 문장입니다",
            answerTitle: "정답 글",
            choices: ["정답 글", "다른 글", "또 다른 글"],
            language: .japanese
        )
        var session = RecallSession(puzzle: puzzle)

        XCTAssertFalse(session.choose("다른 글"))
        XCTAssertFalse(session.isComplete)
        XCTAssertTrue(session.isWrong("다른 글"))
        XCTAssertTrue(session.choose("정답 글"))
        XCTAssertTrue(session.isComplete)
    }

    // MARK: - Spot the difference

    func testSpotChangesExactlyOneCharacter() {
        let story = article(
            title: "여행",
            sentences: [sentence(text: "きょうはとてもいいあめでした")]
        )
        guard let puzzle = SpotGenerator.makePuzzle(
            from: story.sentences[0],
            article: story,
            pick: { $0.first },
            replace: { $0.first }
        ) else {
            return XCTFail("문장에 바꿀 글자가 있어야 해요")
        }

        XCTAssertEqual(puzzle.cells.count, Array(puzzle.shown).count)
        XCTAssertEqual(puzzle.original.count, puzzle.shown.count)

        let differences = zip(Array(puzzle.original), Array(puzzle.shown)).filter { $0 != $1 }
        XCTAssertEqual(differences.count, 1)
        XCTAssertEqual(
            String(Array(puzzle.shown)[puzzle.wrongIndex]),
            String(differences[0].1)
        )
    }

    func testSpotIgnoresShortAndNonJapaneseText() {
        let story = article(title: "짧은 글", sentences: [sentence(text: "あめ")])
        XCTAssertNil(SpotGenerator.makePuzzle(from: story.sentences[0], article: story))

        let english = article(
            title: "English",
            language: .english,
            sentences: [sentence(text: "the quick brown fox jumps over the lazy dog")]
        )
        XCTAssertTrue(
            SpotGenerator.puzzles(
                articles: [english],
                openedArticleIDs: [english.id]
            ).isEmpty
        )
    }

    // MARK: - Daily rotation

    func testDailyChallengeIsStableWithinADayAndMovesTheNextDay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        let day = calendar.date(from: DateComponents(year: 2026, month: 11, day: 22, hour: 9))!
        let evening = calendar.date(from: DateComponents(year: 2026, month: 11, day: 22, hour: 23))!
        let nextDay = calendar.date(byAdding: .day, value: 1, to: day)!
        let modes: [GameMode] = [.kanaMatch, .kanaPath, .hiddenFind, .spotDiff]

        let morning = DailyChallenge.today(available: modes, date: day, calendar: calendar)
        let night = DailyChallenge.today(available: modes, date: evening, calendar: calendar)
        let tomorrow = DailyChallenge.today(available: modes, date: nextDay, calendar: calendar)

        XCTAssertEqual(morning, night)
        XCTAssertNotEqual(morning?.mode, tomorrow?.mode)
        XCTAssertEqual(morning?.dateKey, "2026-11-22")
    }

    func testDailyChallengeWithoutMaterialIsNil() {
        XCTAssertNil(DailyChallenge.today(available: []))
    }

    func testDailyChallengeOnlyPicksAvailableModes() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul") ?? .current
        let modes: [GameMode] = [.kanaListen, .spotDiff]

        for offset in 0..<14 {
            let date = calendar.date(
                byAdding: .day,
                value: offset,
                to: calendar.date(from: DateComponents(year: 2026, month: 11, day: 1))!
            )!
            let challenge = DailyChallenge.today(available: modes, date: date, calendar: calendar)
            XCTAssertNotNil(challenge)
            XCTAssertTrue(modes.contains(challenge!.mode))
        }
    }
}
