import SwiftUI
import QuickHeadlineCore

/// "틀린 글자 찾기" — one kana in a sentence the reader already met has been
/// swapped for a look-alike. Tap the cell that changed.
struct SpotDiffView: View {
    let puzzles: [SpotPuzzle]
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var index: Int
    @State private var session: SpotSession
    @State private var shakeIndex: Int?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(
        puzzles: [SpotPuzzle],
        onClose: @escaping () -> Void,
        onFinish: @escaping () -> Void
    ) {
        self.puzzles = puzzles
        self.onClose = onClose
        self.onFinish = onFinish
        _index = State(initialValue: 0)
        _session = State(initialValue: SpotSession(puzzle: puzzles.first ?? Self.placeholder))
    }

    private static let placeholder = SpotPuzzle(
        sentenceID: UUID(),
        articleID: UUID(),
        articleTitle: "",
        original: "",
        shown: "",
        cells: [],
        wrongIndex: 0,
        reading: "",
        meaning: "",
        language: .japanese
    )

    private var puzzle: SpotPuzzle { session.puzzle }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            statusLine
            board

            if session.isComplete {
                completionCard
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private var statusLine: some View {
        HStack(spacing: 8) {
            Text(L("바뀐 글자 하나를 찾아보세요."))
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

    private var board: some View {
        QNGameCard(padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 6) {
                    Text(L("읽었던 문장"))
                        .font(QNFont.caption(9.5).weight(.semibold))
                        .tracking(1.4)
                        .foregroundStyle(QNGameColor.inkFaint)
                    Spacer()
                    if let title = puzzle.articleTitle.isEmpty ? nil : puzzle.articleTitle {
                        Text(title)
                            .font(QNFont.caption(9.5))
                            .foregroundStyle(QNGameColor.inkFaint)
                            .lineLimit(1)
                    }
                }

                FlowLayout(horizontalSpacing: 4, verticalSpacing: 6) {
                    ForEach(Array(puzzle.cells.enumerated()), id: \.offset) { offset, cell in
                        if cell.trimmingCharacters(in: .whitespaces).isEmpty {
                            Color.clear.frame(width: 7, height: 34)
                        } else {
                            cellButton(cell, at: offset)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func cellButton(_ cell: String, at offset: Int) -> some View {
        let found = session.isComplete && offset == puzzle.wrongIndex
        let missed = session.misses.contains(offset)
        return Button {
            tap(offset)
        } label: {
            Text(cell)
                .font(.system(size: 20, weight: .medium, design: .serif))
                .foregroundStyle(found ? QNGameColor.ink : (missed ? QNGameColor.inkFaint : QNGameColor.ink))
                .frame(minWidth: 30)
                .frame(height: 34)
                .padding(.horizontal, 2)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(found ? QNGameColor.gold.opacity(0.28) : QNGameColor.paper)
                        .opacity(missed ? 0.45 : 1)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(
                            found
                                ? QNGameColor.gold
                                : (missed
                                    ? QNGameColor.vermilion.opacity(0.65)
                                    : QNGameColor.paperLine),
                            style: StrokeStyle(lineWidth: 1, dash: missed ? [3, 2] : [])
                        )
                )
                .offset(x: shakeIndex == offset ? 4 : 0)
        }
        .buttonStyle(.plain)
        .disabled(found)
        .accessibilityLabel(cell)
    }

    private func tap(_ offset: Int) {
        let hit = session.choose(offset)
        guard !hit else {
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.16)) {}
            return
        }
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 0.08).repeatCount(1, autoreverses: true)) {
            shakeIndex = offset
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            withAnimation(.easeOut(duration: 0.12)) { shakeIndex = nil }
        }
    }

    private var completionCard: some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("바뀐 글자를 찾았어요"))
                            .font(.system(size: 19, weight: .bold, design: .serif))
                            .foregroundStyle(QNGameColor.ink)
                        Text(L("원래는 「%@」였어요", puzzle.originalCharacter))
                            .font(QNFont.caption(11))
                            .foregroundStyle(QNGameColor.inkMuted)
                    }
                    Spacer(minLength: 8)
                    HankoStamp(text: "見事", size: 46)
                }
                if !puzzle.meaning.isEmpty {
                    Text(puzzle.meaning)
                        .font(QNFont.caption(11.5))
                        .foregroundStyle(QNGameColor.inkSoft)
                        .fixedSize(horizontal: false, vertical: true)
                }
                HStack(spacing: 8) {
                    if puzzles.count > 1 {
                        Button(L("다음 문장")) { next() }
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
            session = SpotSession(puzzle: puzzles[nextIndex])
        }
    }
}
