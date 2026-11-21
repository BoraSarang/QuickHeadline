import SwiftUI
import QuickHeadlineCore

/// A captured round of material. The content is frozen when the game starts,
/// so new reading that arrives mid-round cannot change the board.
struct CollectionGame: Identifiable {
    let id = UUID()
    let mode: GameMode
    let content: GameContent
}

struct GameContainerView: View {
    let game: CollectionGame
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            header
            Rectangle()
                .fill(QNColor.line)
                .frame(height: 1)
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
                    }
                }
                .frame(maxWidth: 760)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 28)
                .padding(.top, 22)
                .padding(.bottom, 36)
            }
        }
        .background(QNColor.bg)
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

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(QNFont.display(26))
                    .foregroundStyle(QNColor.text)
                Text(subtitle)
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNColor.muted)
            }
            Spacer()
            Button {
                onClose()
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .semibold))
                    Text(L("그만두기"))
                }
            }
            .buttonStyle(QNSecondaryButtonStyle())
            .keyboardShortcut(.cancelAction)
        }
        .padding(.horizontal, 28)
        .padding(.top, 22)
        .padding(.bottom, 14)
    }

    private var title: String {
        switch game.mode {
        case .kanaMatch: return L("가나 짝")
        case .wordMatch: return L("단어 짝")
        case .sentenceScramble: return L("문장 조각")
        }
    }

    private var subtitle: String {
        switch game.mode {
        case .kanaMatch:
            return L("만난 글자로 짝을 맞춰요. 점수는 없어요.")
        case .wordMatch:
            return L("내가 눌렀던 단어로 놀아요.")
        case .sentenceScramble:
            return L("읽던 문장을 원래 순서로 놓아 보세요.")
        }
    }
}
