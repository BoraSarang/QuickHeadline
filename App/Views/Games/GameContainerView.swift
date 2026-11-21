import SwiftUI
import QuickHeadlineCore

/// A captured round of material. The content is frozen when the game starts,
/// so new reading that arrives mid-round cannot change the board.
struct CollectionGame: Identifiable {
    let id = UUID()
    let mode: GameMode
    let content: GameContent
}

/// One round on the washi board. The window frame, title and seal live in
/// `GameWindowView`; this view only lays out the game itself.
struct GameContainerView: View {
    let game: CollectionGame
    let speak: (String) -> Void
    let onClose: () -> Void

    var body: some View {
        ScrollView {
            Group {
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
                        onClose: onClose
                    )
                case .wordMatch:
                    wordMatchView
                case .sentenceScramble:
                    SentenceScrambleView(
                        puzzles: game.content.sentencePuzzles,
                        onClose: onClose
                    )
                case .kanaPath:
                    KanaPathView(
                        kana: game.content.kanaPathKana,
                        onClose: onClose
                    )
                case .hiddenFind:
                    HiddenFindView(
                        puzzles: game.content.hiddenFindPuzzles,
                        onClose: onClose
                    )
                case .sentenceWorkshop:
                    SentenceScrambleView(
                        puzzles: game.content.sentencePuzzles,
                        variants: true,
                        onClose: onClose
                    )
                case .wordChain:
                    wordChainView
                case .kanaListen:
                    KanaListenView(
                        pairs: game.content.kanaListenPairs,
                        speak: speak,
                        onClose: onClose
                    )
                }
            }
            .frame(maxWidth: 780)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 2)
        }
        .scrollIndicators(.hidden)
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
            onClose: onClose
        )
    }

    private var wordChainView: some View {
        let language = game.content.wordChainLanguage() ?? game.content.preferredLanguage
        return WordChainView(
            words: game.content.wordPairs(for: language),
            language: language,
            onClose: onClose
        )
    }
}
