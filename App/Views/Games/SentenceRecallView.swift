import SwiftUI
import QuickHeadlineCore

/// "어디서 봤더라" — a sentence from a story the reader opened, and four titles.
/// The answer is reading memory, not language knowledge.
struct SentenceRecallView: View {
    let puzzles: [RecallPuzzle]
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var index: Int
    @State private var session: RecallSession
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        puzzles: [RecallPuzzle],
        onClose: @escaping () -> Void,
        onFinish: @escaping () -> Void
    ) {
        self.puzzles = puzzles
        self.onClose = onClose
        self.onFinish = onFinish
        _index = State(initialValue: 0)
        _session = State(initialValue: RecallSession(puzzle: puzzles.first ?? Self.placeholder))
    }

    private static let placeholder = RecallPuzzle(
        sentenceID: UUID(),
        articleID: UUID(),
        text: "",
        reading: "",
        meaning: "",
        answerTitle: "",
        choices: [],
        language: .japanese
    )

    private var puzzle: RecallPuzzle { session.puzzle }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            statusLine

            sentenceCard

            if session.isComplete {
                completionCard
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else {
                choices
            }
        }
    }

    // MARK: - Status

    private var statusLine: some View {
        HStack(spacing: 8) {
            Text(L("이 문장은 어느 글에서 나왔을까요?"))
                .font(QNFont.caption(12))
                .foregroundStyle(QNGameColor.inkMuted)
            Spacer()
            if puzzles.count > 1 {
                Text(L("%d / %d", index + 1, puzzles.count))
                    .font(QNFont.caption(10).weight(.medium))
                    .foregroundStyle(QNGameColor.inkSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(QNGameColor.paperShade))
            }
        }
    }

    // MARK: - Sentence

    private var sentenceCard: some View {
        QNGameCard(padding: 22) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("읽었던 문장"))
                    .font(QNFont.caption(9.5).weight(.semibold))
                    .tracking(1.4)
                    .foregroundStyle(QNGameColor.inkFaint)
                Text(puzzle.text)
                    .font(.system(size: 20, weight: .regular, design: .serif))
                    .lineSpacing(7)
                    .foregroundStyle(QNGameColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                    .textSelection(.enabled)
                if session.isComplete {
                    reveal
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var reveal: some View {
        VStack(alignment: .leading, spacing: 4) {
            if !puzzle.reading.isEmpty, puzzle.reading != puzzle.text {
                Text(puzzle.reading)
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNGameColor.inkMuted)
            }
            if !puzzle.meaning.isEmpty {
                Text(puzzle.meaning)
                    .font(QNFont.caption(12))
                    .foregroundStyle(QNGameColor.inkSoft)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 2)
    }

    // MARK: - Choices

    private var choices: some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: 300, maximum: 380), spacing: 10)],
            spacing: 10
        ) {
            ForEach(puzzle.choices, id: \.self) { title in
                choiceButton(title)
            }
        }
    }

    private func choiceButton(_ title: String) -> some View {
        let wrong = session.isWrong(title)
        return Button {
            tap(title)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: "text.book.closed")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(wrong ? QNGameColor.inkFaint : QNGameColor.jade)
                Text(title)
                    .font(QNFont.body(13).weight(.medium))
                    .foregroundStyle(QNGameColor.ink)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
            }
            .padding(.horizontal, 13)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(QNGameColor.card)
                    .opacity(wrong ? 0.55 : 1)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        wrong ? QNGameColor.vermilion.opacity(0.65) : QNGameColor.paperLine,
                        style: StrokeStyle(lineWidth: 1, dash: wrong ? [4, 3] : [])
                    )
            )
        }
        .buttonStyle(.plain)
        .disabled(wrong)
        .accessibilityLabel(title)
        .accessibilityValue(wrong ? L("틀림") : "")
    }

    private func tap(_ title: String) {
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
            session.choose(title)
        }
    }

    // MARK: - Completion

    private var completionCard: some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("출처를 찾았어요"))
                            .font(.system(size: 19, weight: .bold, design: .serif))
                            .foregroundStyle(QNGameColor.ink)
                        Text(puzzle.answerTitle)
                            .font(QNFont.caption(11))
                            .foregroundStyle(QNGameColor.inkMuted)
                            .lineLimit(2)
                    }
                    Spacer(minLength: 8)
                    HankoStamp(text: "見事", size: 46)
                }
                HStack(spacing: 8) {
                    if puzzles.count > 1 {
                        Button(L("다음 글")) { next() }
                            .buttonStyle(QNGamePrimaryButtonStyle())
                    }
                    Button(L("한 판으로")) { onClose() }
                        .buttonStyle(QNGameSecondaryButtonStyle())
                    Spacer()
                }
            }
        }
        .onAppear { onFinish() }
    }

    private func next() {
        guard !puzzles.isEmpty else { return }
        let nextIndex = (index + 1) % puzzles.count
        withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {
            index = nextIndex
            session = RecallSession(puzzle: puzzles[nextIndex])
        }
    }
}
