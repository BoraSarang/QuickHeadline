import XCTest
@testable import QuickHeadlineCore

/// GAMES v0.2 stage 3: memory pairs, 5×5 listening bingo and the weekly
/// collection with its bookmark.
final class StageThreeTests: XCTestCase {
    private struct SeededGenerator: RandomNumberGenerator {
        private var state: UInt64
        init(seed: UInt64) { state = seed &* 6_364_136_223_846_793_005 &+ 1 }

        mutating func next() -> UInt64 {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return state
        }
    }

    private var calendar: Calendar {
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return calendar
    }

    private var kana: [String] {
        Array("あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん")
            .map(String.init)
    }

    // MARK: - Memory

    func testMemorySessionMatchesAndMisses() {
        var rng = SeededGenerator(seed: 5)
        let pairs = [
            MemoryPair(term: "あ", answer: "아"),
            MemoryPair(term: "い", answer: "이"),
            MemoryPair(term: "う", answer: "우")
        ]
        guard var session = MemorySession(pairs: pairs, using: &rng) else {
            return XCTFail("missing session")
        }
        XCTAssertEqual(session.cards.count, 6)
        XCTAssertEqual(session.pairCount, 3)

        let first = session.cards[0]
        let match = session.cards.firstIndex {
            $0.pairID == first.pairID && $0.id != first.id
        }!
        XCTAssertEqual(session.flip(0), .first)
        XCTAssertEqual(session.flip(match), .match)
        XCTAssertEqual(session.matchedCount, 1)
        XCTAssertTrue(session.faceUp.isEmpty)

        let otherIDs = Array(Set(session.cards.map(\.pairID)).subtracting([first.pairID]))
        let a = session.cards.firstIndex { $0.pairID == otherIDs[0] }!
        let b = session.cards.firstIndex {
            $0.pairID == otherIDs[1] && $0.id != session.cards[a].id
        }!
        XCTAssertEqual(session.flip(a), .first)
        XCTAssertEqual(session.flip(b), .miss)
        XCTAssertEqual(session.faceUp.count, 2)
        session.hideMismatch()
        XCTAssertTrue(session.faceUp.isEmpty)
    }

    func testMemoryIgnoresThirdTapAndMatchedCards() {
        var rng = SeededGenerator(seed: 7)
        let pairs = (0..<4).map { MemoryPair(term: "t\($0)", answer: "a\($0)") }
        guard var session = MemorySession(pairs: pairs, using: &rng) else {
            return XCTFail("missing session")
        }

        XCTAssertEqual(session.flip(0), .first)
        let second = session.cards.indices.first { $0 != 0 }!
        // The second tap is always accepted; a third is not.
        _ = session.flip(second)
        let third = session.cards.indices.first { $0 != 0 && $0 != second }!
        XCTAssertEqual(session.flip(third), .ignored)

        session.hideMismatch()
        // Find a matched pair and prove it cannot be flipped again.
        let pairID = session.cards[0].pairID
        let indices = session.cards.indices.filter { session.cards[$0].pairID == pairID }
        _ = session.flip(indices[0])
        _ = session.flip(indices[1])
        XCTAssertEqual(session.flip(indices[0]), .ignored)
    }

    func testMemoryCompletesWhenEveryPairIsMatched() {
        var rng = SeededGenerator(seed: 11)
        let pairs = (0..<4).map { MemoryPair(term: "t\($0)", answer: "a\($0)") }
        guard var session = MemorySession(pairs: pairs, using: &rng) else {
            return XCTFail("missing session")
        }
        for pairID in Set(session.cards.map(\.pairID)) {
            let indices = session.cards.indices.filter { session.cards[$0].pairID == pairID }
            XCTAssertEqual(session.flip(indices[0]), .first)
            XCTAssertEqual(session.flip(indices[1]), .match)
        }
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(session.matchedCount, 4)
        XCTAssertTrue(session.faceUp.isEmpty)
    }

    func testMemoryGeneratorFiltersDuplicatesAndNeedsThreePairs() {
        var rng = SeededGenerator(seed: 13)
        let duplicates = [
            MemoryPair(term: "あ", answer: "아"),
            MemoryPair(term: "あ", answer: "아"),
            MemoryPair(term: "い", answer: "이")
        ]
        XCTAssertNil(MemoryGenerator.make(pairs: duplicates, using: &rng))

        let pairs = (0..<10).map { MemoryPair(term: "t\($0)", answer: "a\($0)") }
        let session = MemoryGenerator.make(pairs: pairs, limit: 6, using: &rng)
        XCTAssertEqual(session?.pairCount, 6)
        XCTAssertEqual(session?.cards.count, 12)
        XCTAssertEqual(Set(session?.cards.map(\.pairID) ?? []).count, 6)
    }

    // MARK: - Kana bingo

    func testBingoPuzzleHasTwentyFiveUniqueCellsAndFiveCalls() {
        var rng = SeededGenerator(seed: 17)
        guard let puzzle = KanaBingoGenerator.make(kana: kana, using: &rng) else {
            return XCTFail("missing puzzle")
        }
        XCTAssertEqual(puzzle.cells.count, 25)
        XCTAssertEqual(Set(puzzle.cells).count, 25)
        XCTAssertEqual(puzzle.line.count, 5)
        XCTAssertEqual(Set(puzzle.line).count, 5)
        XCTAssertEqual(puzzle.callOrder.count, 5)
        XCTAssertEqual(Set(puzzle.callOrder), Set(puzzle.line))
        XCTAssertEqual(puzzle.lines.count, 12)
        XCTAssertTrue(puzzle.lines.allSatisfy { $0.count == 5 })
    }

    func testBingoNeedsTwentyFiveKana() {
        var rng = SeededGenerator(seed: 19)
        XCTAssertNil(KanaBingoGenerator.make(kana: Array(kana.prefix(24)), using: &rng))
        XCTAssertNotNil(KanaBingoGenerator.make(kana: Array(kana.prefix(25)), using: &rng))
    }

    func testBingoWrongTapKeepsTheSameTarget() {
        var rng = SeededGenerator(seed: 23)
        guard let puzzle = KanaBingoGenerator.make(kana: kana, using: &rng) else {
            return XCTFail("missing puzzle")
        }
        var session = KanaBingoSession(puzzle: puzzle)
        let target = session.targetIndex!
        let wrong = puzzle.cells.indices.first { $0 != target }!
        XCTAssertEqual(session.tap(wrong), .wrong)
        XCTAssertEqual(session.targetIndex, target)
        XCTAssertEqual(session.completedCount, 0)
    }

    func testBingoCompletesItsLine() {
        var rng = SeededGenerator(seed: 29)
        guard let puzzle = KanaBingoGenerator.make(kana: kana, using: &rng) else {
            return XCTFail("missing puzzle")
        }
        var session = KanaBingoSession(puzzle: puzzle)
        XCTAssertEqual(session.targetKana, puzzle.cells[puzzle.callOrder[0]])
        XCTAssertEqual(session.spokenText, "\(session.targetKana!)。\(session.targetKana!)。")

        for index in 0..<4 {
            let target = session.targetIndex!
            XCTAssertEqual(session.tap(target), .marked)
            XCTAssertEqual(session.completedCount, index + 1)
            XCTAssertFalse(session.isComplete)
        }
        XCTAssertEqual(session.tap(session.targetIndex!), .completed)
        XCTAssertTrue(session.isComplete)
        XCTAssertEqual(session.marked, Set(puzzle.line))
        XCTAssertNil(session.targetKana)
        XCTAssertEqual(session.tap(puzzle.line[0]), .ignored)
    }

    // MARK: - Weekly challenge

    private var sunday: Date {
        var components = DateComponents()
        components.year = 2026
        components.month = 11
        components.day = 22
        components.hour = 12
        return calendar.date(from: components)!
    }

    func testSameWeekKeepsTheSameThemeAndKey() {
        let saturday = calendar.date(byAdding: .day, value: -1, to: sunday)!
        let a = WeeklyCatalog.challenge(for: sunday, calendar: calendar)
        let b = WeeklyCatalog.challenge(for: saturday, calendar: calendar)
        XCTAssertEqual(a.weekKey, b.weekKey)
        XCTAssertEqual(a.theme.id, b.theme.id)
        XCTAssertEqual(a.id, b.id)
    }

    func testConsecutiveWeeksRotateThemes() {
        let start = WeeklyCatalog.weekStart(for: sunday, calendar: calendar)!
        var themes = Set<String>()
        for offset in 0..<WeeklyCatalog.themes.count {
            let date = calendar.date(byAdding: .day, value: offset * 7, to: start)!
            let challenge = WeeklyCatalog.challenge(for: date, calendar: calendar)
            themes.insert(challenge.theme.id)
        }
        XCTAssertEqual(themes.count, WeeklyCatalog.themes.count)
    }

    func testWeekStartIsMondayMidnight() {
        let start = WeeklyCatalog.weekStart(for: sunday, calendar: calendar)!
        XCTAssertEqual(calendar.component(.weekday, from: start), 2)
        XCTAssertEqual(calendar.component(.hour, from: start), 0)
    }

    func testWeeklyStepsAreWeekSpecific() {
        let challenge = WeeklyCatalog.challenge(for: sunday, calendar: calendar)
        XCTAssertEqual(challenge.stepCount, 3)
        XCTAssertEqual(challenge.steps.map(\.kind), [.memory, .wordMatch, .scramble])

        let cleared: Set<String> = [challenge.stepID(0), challenge.stepID(2)]
        XCTAssertEqual(challenge.completedCount(cleared: cleared), 2)
        XCTAssertFalse(challenge.isComplete(cleared: cleared))
        XCTAssertEqual(challenge.nextStepIndex(cleared: cleared), 1)

        let all = Set(challenge.steps.indices.map(challenge.stepID))
        XCTAssertTrue(challenge.isComplete(cleared: all))
        XCTAssertNil(challenge.nextStepIndex(cleared: all))

        let nextWeek = WeeklyCatalog.challenge(
            for: calendar.date(byAdding: .day, value: 7, to: sunday)!,
            calendar: calendar
        )
        XCTAssertNotEqual(challenge.stepID(0), nextWeek.stepID(0))
        XCTAssertNotEqual(challenge.bookmarkID, nextWeek.bookmarkID)
    }

    func testWeeklyBoardsCarryPlayableMaterial() {
        for theme in WeeklyCatalog.themes {
            XCTAssertEqual(theme.steps.count, 3, theme.id)
            XCTAssertEqual(theme.steps[0].memoryPairs.count, 6, theme.id)
            XCTAssertTrue(theme.steps[0].memoryPairs.allSatisfy {
                !$0.term.isEmpty && !$0.answer.isEmpty
            })
            XCTAssertEqual(theme.steps[1].wordPairs.count, 5, theme.id)
            XCTAssertEqual(theme.steps[2].sentences.count, 4, theme.id)
            XCTAssertFalse(theme.steps[2].sentencePuzzles.isEmpty, theme.id)
        }
    }

    func testBookmarkRoundTripAndWeekStart() {
        let challenge = WeeklyCatalog.challenge(for: sunday, calendar: calendar)
        let bookmark = WeeklyCatalog.bookmark(for: challenge.bookmarkID, calendar: calendar)
        XCTAssertEqual(bookmark?.weekKey, challenge.weekKey)
        XCTAssertEqual(bookmark?.theme.id, challenge.theme.id)
        XCTAssertEqual(bookmark?.id, challenge.bookmarkID)

        let start = WeeklyCatalog.weekStart(forWeekKey: challenge.weekKey, calendar: calendar)
        XCTAssertNotNil(start)
        XCTAssertEqual(calendar.component(.weekday, from: start!), 2)
        XCTAssertEqual(WeeklyCatalog.weekStart(for: sunday, calendar: calendar), start)
    }

    func testMalformedBookmarkIsIgnored() {
        XCTAssertNil(WeeklyCatalog.bookmark(for: "not-a-bookmark"))
        XCTAssertNil(WeeklyCatalog.bookmark(for: "b-2026-W48-unknown"))
        XCTAssertNil(WeeklyCatalog.bookmark(for: "b-2026-W48"))
    }
}
