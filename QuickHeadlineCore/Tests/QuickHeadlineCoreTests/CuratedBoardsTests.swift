import XCTest
@testable import QuickHeadlineCore

/// GAMES v0.2 stage 2: the hand-made 短編集 catalog and its unlock rules.
final class CuratedBoardsTests: XCTestCase {
    func testCatalogHasFiveChaptersAndThirtyBoards() {
        XCTAssertEqual(CuratedCatalog.chapters.count, 5)
        XCTAssertEqual(CuratedCatalog.boardCount, 30)
        for chapter in CuratedCatalog.chapters {
            XCTAssertEqual(CuratedCatalog.boards(inChapter: chapter.number).count, 6)
        }
    }

    func testBoardIdentifiersAreUniqueAndOrdered() {
        let ids = CuratedCatalog.boards.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count)

        for chapter in CuratedCatalog.chapters {
            let boards = CuratedCatalog.boards(inChapter: chapter.number)
            XCTAssertEqual(boards.map(\.index), Array(0..<boards.count))
        }
    }

    func testChapterStarRequirementsRampUp() {
        XCTAssertEqual(CuratedCatalog.chapters.map(\.starRequirement), [0, 5, 10, 15, 20])
        XCTAssertTrue(CuratedCatalog.isChapterOpen(1, stars: 0))
        XCTAssertFalse(CuratedCatalog.isChapterOpen(2, stars: 4))
        XCTAssertTrue(CuratedCatalog.isChapterOpen(2, stars: 5))
        XCTAssertFalse(CuratedCatalog.isChapterOpen(5, stars: 19))
        XCTAssertTrue(CuratedCatalog.isChapterOpen(5, stars: 20))
    }

    func testBoardsOpenInOrderInsideAChapter() {
        let boards = CuratedCatalog.boards(inChapter: 1)
        XCTAssertTrue(CuratedCatalog.isBoardOpen(boards[0], cleared: [], stars: 0))
        XCTAssertFalse(CuratedCatalog.isBoardOpen(boards[1], cleared: [], stars: 0))
        XCTAssertTrue(
            CuratedCatalog.isBoardOpen(boards[1], cleared: [boards[0].id], stars: 0)
        )
        XCTAssertFalse(
            CuratedCatalog.isBoardOpen(boards[2], cleared: [boards[0].id], stars: 0)
        )
    }

    func testLockedChapterKeepsAllItsBoardsClosed() {
        let boards = CuratedCatalog.boards(inChapter: 3)
        XCTAssertFalse(CuratedCatalog.isBoardOpen(boards[0], cleared: [], stars: 9))
        XCTAssertTrue(CuratedCatalog.isBoardOpen(boards[0], cleared: [], stars: 10))
    }

    func testChapterCompletionNeedsEveryBoard() {
        let boards = CuratedCatalog.boards(inChapter: 1)
        var cleared = Set(boards.prefix(5).map(\.id))
        XCTAssertEqual(CuratedCatalog.clearedCount(inChapter: 1, cleared: cleared), 5)
        XCTAssertFalse(CuratedCatalog.isChapterComplete(1, cleared: cleared))

        cleared.insert(boards[5].id)
        XCTAssertTrue(CuratedCatalog.isChapterComplete(1, cleared: cleared))
    }

    func testNextBoardSkipsClearedAndRespectsLocks() {
        let boards = CuratedCatalog.boards(inChapter: 1)
        XCTAssertEqual(CuratedCatalog.nextBoard(cleared: [], stars: 0)?.id, boards[0].id)
        XCTAssertEqual(
            CuratedCatalog.nextBoard(cleared: [boards[0].id], stars: 0)?.id,
            boards[1].id
        )
        let all = Set(CuratedCatalog.boards.map(\.id))
        XCTAssertNil(CuratedCatalog.nextBoard(cleared: all, stars: 99))
    }

    func testKanaBoardsCarryPlayableMaterial() {
        for board in CuratedCatalog.boards where [.kanaMatch, .kanaListen, .kanaPath].contains(board.kind) {
            XCTAssertFalse(board.kana.isEmpty, board.id)
            XCTAssertEqual(board.kanaPairs.count, board.kana.count)
            XCTAssertTrue(board.kanaPairs.allSatisfy { !$0.reading.isEmpty }, board.id)

            switch board.kind {
            case .kanaListen:
                XCTAssertGreaterThanOrEqual(board.kana.count, KanaListenGenerator.minimumKana, board.id)
            case .kanaPath:
                XCTAssertGreaterThanOrEqual(board.kana.count, KanaPathGenerator.minimumKana, board.id)
                XCTAssertNotNil(KanaPathGenerator.make(kana: board.kana), board.id)
            default:
                break
            }
        }
    }

    func testWordBoardsCarryFivePairs() {
        for board in CuratedCatalog.boards where board.kind == .wordMatch {
            XCTAssertEqual(board.wordPairs.count, 5, board.id)
            XCTAssertTrue(board.wordPairs.allSatisfy { !$0.reading.isEmpty && !$0.meaning.isEmpty })
            XCTAssertTrue(board.wordPairs.allSatisfy { $0.language == .japanese })
        }
    }

    func testSentenceBoardsJoinBackToTheirText() {
        for board in CuratedCatalog.boards where board.kind == .scramble {
            XCTAssertFalse(board.sentences.isEmpty, board.id)
            for sentence in board.sentences {
                XCTAssertTrue((3...5).contains(sentence.tokens.count), board.id)
                XCTAssertEqual(sentence.text, sentence.tokens.joined())
                XCTAssertFalse(sentence.reading.isEmpty, board.id)
                XCTAssertFalse(sentence.meaning.isEmpty, board.id)
            }
            let puzzles = board.sentencePuzzles
            XCTAssertEqual(puzzles.count, board.sentences.count)
            XCTAssertEqual(Set(puzzles.map(\.sentenceID)).count, puzzles.count)
            XCTAssertTrue(puzzles.allSatisfy { $0.language == .japanese })
        }
    }

    func testBoardModesMapToExistingGames() {
        XCTAssertEqual(CuratedCatalog.board("c1-1")?.mode, .kanaMatch)
        XCTAssertEqual(CuratedCatalog.board("c1-2")?.mode, .kanaListen)
        XCTAssertEqual(CuratedCatalog.board("c1-3")?.mode, .kanaPath)
        XCTAssertEqual(CuratedCatalog.board("c3-1")?.mode, .wordMatch)
        XCTAssertEqual(CuratedCatalog.board("c4-1")?.mode, .sentenceScramble)
        XCTAssertEqual(CuratedCatalog.board("c5-1")?.mode, .kanaMatch)
    }

    func testScriptMatchBoardPairsHiraganaWithKatakana() {
        guard let board = CuratedCatalog.board("c5-1") else { return XCTFail("missing board") }
        XCTAssertEqual(board.kind, .scriptMatch)
        XCTAssertEqual(board.scriptPairs.count, 5)
        XCTAssertEqual(board.scriptPairs.map(\.katakana), ["ア", "カ", "サ", "タ", "ナ"])
        XCTAssertEqual(Set(board.scriptPairs.map(\.katakana)).count, 5)
        XCTAssertTrue(board.scriptPairs.allSatisfy { $0.hiragana != $0.katakana })
    }

    func testScriptMatchDropsCharactersWithoutKatakana() {
        let board = CuratedBoard(
            id: "test",
            chapter: 5,
            index: 0,
            title: "t",
            subtitle: "s",
            kind: .scriptMatch,
            kana: ["あ", "漢", "ア", "か"]
        )
        XCTAssertEqual(board.scriptPairs.map(\.hiragana), ["あ", "か"])
        XCTAssertEqual(board.scriptPairs.map(\.katakana), ["ア", "カ"])
    }

    func testSentenceIdentifiersAreStableBetweenCalls() {
        guard let board = CuratedCatalog.board("c4-1") else { return XCTFail("missing board") }
        XCTAssertEqual(board.sentencePuzzles.map(\.sentenceID), board.sentencePuzzles.map(\.sentenceID))
    }
}
