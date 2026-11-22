import SwiftUI
import QuickHeadlineCore

/// A captured round of material. The content is frozen when the game starts,
/// so new reading that arrives mid-round cannot change the board.
struct CollectionGame: Identifiable {
    let id = UUID()
    let mode: GameMode
    let content: GameContent
    /// When set, the round is one hand-made board and the mode strip is hidden:
    /// the board decides its own material.
    var curated: CuratedBoard? = nil
    /// When set, the board is one step of this week's three-board collection.
    var weekly: WeeklyChallenge? = nil
    var stepIndex: Int? = nil

    /// What this round marks as finished. Weekly steps use a week-specific id,
    /// so the same theme can be played again in a later week.
    var clearedID: String? {
        if let weekly, let stepIndex { return weekly.stepID(stepIndex) }
        return curated?.id
    }
}

/// One round on the washi board. The window frame, title and seal live in
/// `GameWindowView`; this view only lays out the game itself.
struct GameContainerView: View {
    let game: CollectionGame
    let speak: (String) -> Void
    let onClose: () -> Void
    let onFinish: () -> Void

    var body: some View {
        ScrollView {
            Group {
                if let board = game.curated {
                    curatedContent(board)
                } else {
                    freePlayContent
                }
            }
            .frame(maxWidth: 780)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
    }

    // MARK: - Curated board

    @ViewBuilder
    private func curatedContent(_ board: CuratedBoard) -> some View {
        switch board.kind {
        case .kanaMatch:
            MatchBoardView(
                pairs: board.kanaPairs.map { pair in
                    MatchPair(
                        id: pair.character,
                        term: pair.character,
                        answer: pair.reading,
                        hint: board.title
                    )
                },
                limit: board.kanaPairs.count,
                style: .kana,
                onClose: onClose,
                onFinish: onFinish
            )
        case .scriptMatch:
            MatchBoardView(
                pairs: board.scriptPairs.map { pair in
                    MatchPair(
                        id: pair.hiragana,
                        term: pair.hiragana,
                        answer: pair.katakana,
                        hint: board.title
                    )
                },
                limit: board.scriptPairs.count,
                style: .kana,
                onClose: onClose,
                onFinish: onFinish
            )
        case .kanaListen:
            KanaListenView(
                pairs: board.kanaPairs,
                speak: speak,
                rounds: 3,
                onClose: onClose,
                onFinish: onFinish
            )
        case .kanaPath:
            KanaPathView(
                kana: board.kana,
                onClose: onClose,
                onFinish: onFinish
            )
        case .wordMatch:
            MatchBoardView(
                pairs: board.wordPairs.map { pair in
                    MatchPair(
                        id: pair.id,
                        term: pair.word,
                        answer: pair.meaning,
                        hint: pair.reading
                    )
                },
                limit: board.wordPairs.count,
                style: .word(.japanese),
                onClose: onClose,
                onFinish: onFinish
            )
        case .scramble:
            SentenceScrambleView(
                puzzles: board.sentencePuzzles,
                goal: board.sentences.count,
                onClose: onClose,
                onFinish: onFinish
            )
        case .memory:
            MemoryView(
                pairs: board.memoryPairs,
                onClose: onClose,
                onFinish: onFinish
            )
        }
    }

    // MARK: - Free play

    @ViewBuilder
    private var freePlayContent: some View {
        switch game.mode {
        case .kanaMatch:
            MatchBoardView(
                pairs: game.content.kanaPairs.map { pair in
                    MatchPair(
                        id: pair.character,
                        term: pair.character,
                        answer: pair.reading,
                        hint: pair.sourceTitle
                    )
                },
                limit: GameContent.kanaBoardLimit,
                style: .kana,
                onClose: onClose,
                onFinish: onFinish
            )
        case .wordMatch:
            wordMatchView
        case .sentenceScramble:
            SentenceScrambleView(
                puzzles: game.content.sentencePuzzles,
                onClose: onClose,
                onFinish: onFinish
            )
        case .kanaPath:
            KanaPathView(
                kana: game.content.kanaPathKana,
                onClose: onClose,
                onFinish: onFinish
            )
        case .hiddenFind:
            HiddenFindView(
                puzzles: game.content.hiddenFindPuzzles,
                onClose: onClose,
                onFinish: onFinish
            )
        case .sentenceWorkshop:
            SentenceScrambleView(
                puzzles: game.content.sentencePuzzles,
                variants: true,
                onClose: onClose,
                onFinish: onFinish
            )
        case .wordChain:
            wordChainView
        case .kanaListen:
            KanaListenView(
                pairs: game.content.kanaListenPairs,
                speak: speak,
                onClose: onClose,
                onFinish: onFinish
            )
        case .sentenceRecall:
            SentenceRecallView(
                puzzles: game.content.recallPuzzles,
                onClose: onClose,
                onFinish: onFinish
            )
        case .spotDiff:
            SpotDiffView(
                puzzles: game.content.spotPuzzles,
                onClose: onClose,
                onFinish: onFinish
            )
        case .memory:
            MemoryView(
                pairs: game.content.memoryPairs,
                onClose: onClose,
                onFinish: onFinish
            )
        case .kanaBingo:
            KanaBingoView(
                kana: game.content.kanaBingoKana,
                speak: speak,
                onClose: onClose,
                onFinish: onFinish
            )
        }
    }

    private var wordMatchView: some View {
        let language = game.content.wordLanguage() ?? game.content.preferredLanguage
        return MatchBoardView(
            pairs: game.content.wordPairs(for: language).map { pair in
                MatchPair(
                    id: pair.id,
                    term: pair.word,
                    answer: pair.meaning,
                    hint: pair.sourceTitle
                )
            },
            limit: GameContent.wordBoardLimit,
            style: .word(language),
            onClose: onClose,
            onFinish: onFinish
        )
    }

    private var wordChainView: some View {
        let language = game.content.wordChainLanguage() ?? game.content.preferredLanguage
        return WordChainView(
            words: game.content.wordPairs(for: language),
            language: language,
            onClose: onClose,
            onFinish: onFinish
        )
    }
}
