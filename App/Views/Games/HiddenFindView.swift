import SwiftUI
import QuickHeadlineCore

/// Search a passage the reader already opened for every occurrence of one
/// kana or word. The text stays in reading order; only the target is named.
struct HiddenFindView: View {
    let puzzles: [HiddenFindPuzzle]
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var index: Int
    @State private var session: HiddenFindSession?
    @State private var wrongIndex: Int?
    @State private var shake: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(puzzles: [HiddenFindPuzzle], onClose: @escaping () -> Void, onFinish: @escaping () -> Void = {}) {
        self.puzzles = puzzles
        self.onClose = onClose
        self.onFinish = onFinish
        let start = puzzles.isEmpty ? 0 : Int.random(in: 0..<puzzles.count)
        _index = State(initialValue: start)
        _session = State(initialValue: puzzles.isEmpty ? nil : HiddenFindSession(puzzle: puzzles[start]))
    }

    var body: some View {
        if let session {
            content(session)
        } else {
            emptyState
        }
    }

    private func content(_ session: HiddenFindSession) -> some View {
        let puzzle = session.puzzle
        return VStack(alignment: .leading, spacing: 14) {
            targetHeader(puzzle, session: session)
            passageCard(session)
            if session.isComplete {
                completionCard(session)
                    .onAppear { onFinish() }
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            }
        }
    }

    private func targetHeader(
        _ puzzle: HiddenFindPuzzle,
        session: HiddenFindSession
    ) -> some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(spacing: 1) {
                Text(puzzle.target)
                    .font(.system(size: puzzle.targetKind == .kana ? 34 : 25, weight: .semibold, design: .serif))
                    .foregroundStyle(QNGameColor.vermilion)
                if !puzzle.targetReading.isEmpty {
                    Text(puzzle.targetReading)
                        .font(QNFont.caption(10))
                        .foregroundStyle(QNGameColor.inkMuted)
                }
            }
            .frame(minWidth: 54)
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(QNGameColor.paperShade)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(QNGameColor.paperLine, lineWidth: 1)
            )

            VStack(alignment: .leading, spacing: 3) {
                Text(L("이 글 속에서 ‘%@’를 %d번 찾아보세요.", puzzle.target, session.targetCount))
                    .font(QNFont.body(13).weight(.medium))
                    .foregroundStyle(QNGameColor.ink)
                Text(L("「%@」에서 읽은 글", puzzle.articleTitle))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNGameColor.inkMuted)
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Text(L("%d / %d 찾음", session.foundCount, session.targetCount))
                .font(QNFont.caption(10).weight(.medium))
                .foregroundStyle(QNGameColor.inkSoft)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(Capsule().fill(QNGameColor.paperShade))
        }
    }

    private func passageCard(_ session: HiddenFindSession) -> some View {
        let japanese = session.puzzle.language == .japanese
        return QNGameCard(padding: 16) {
            FlowLayout(
                horizontalSpacing: japanese ? 1 : 4,
                verticalSpacing: japanese ? 2 : 6
            ) {
                ForEach(session.cells) { cell in
                    if cell.isWhitespace {
                        Color.clear
                            .frame(width: japanese ? 3 : 7, height: japanese ? 22 : 20)
                    } else {
                        cellButton(cell, session: session, japanese: japanese)
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func cellButton(
        _ cell: HiddenFindCell,
        session: HiddenFindSession,
        japanese: Bool
    ) -> some View {
        let found = session.found.contains(cell.id)
        let wrong = wrongIndex == cell.id

        return Button {
            tap(cell.id)
        } label: {
            Text(cell.text)
                .font(.system(size: japanese ? 22 : 15, weight: .regular))
                .foregroundStyle(found ? QNGameColor.ink : QNGameColor.inkSoft)
                .padding(.horizontal, japanese ? 1.5 : 3)
                .padding(.vertical, japanese ? 1 : 2)
                .background(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(
                            found
                                ? QNGameColor.gold.opacity(0.24)
                                : (wrong ? QNGameColor.vermilion.opacity(0.10) : Color.clear)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(
                            found
                                ? QNGameColor.gold.opacity(0.55)
                                : (wrong ? QNGameColor.vermilion.opacity(0.75) : Color.clear),
                            style: StrokeStyle(lineWidth: 1, dash: wrong ? [3, 2] : [])
                        )
                )
                .offset(x: wrong ? shake : 0)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(found)
        .accessibilityLabel(cell.text)
        .accessibilityValue(found ? L("찾음") : "")
    }

    private func completionCard(_ session: HiddenFindSession) -> some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L("%d개를 모두 찾았어요", session.targetCount))
                            .font(.system(size: 19, weight: .bold, design: .serif))
                            .foregroundStyle(QNGameColor.ink)
                        Text(L("「%@」", session.puzzle.articleTitle))
                            .font(QNFont.caption(10.5))
                            .foregroundStyle(QNGameColor.inkMuted)
                            .lineLimit(1)
                    }
                    Spacer(minLength: 8)
                    HankoStamp(text: "見事", size: 46)
                }
                HStack(spacing: 8) {
                    Button(L("다음 글")) { nextPuzzle() }
                        .buttonStyle(QNGamePrimaryButtonStyle())
                    Button(L("한 번 더")) { replay() }
                        .buttonStyle(QNGameSecondaryButtonStyle())
                    Button(L("한 판으로")) { onClose() }
                        .buttonStyle(QNGameSecondaryButtonStyle())
                    Spacer()
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 22))
                .foregroundStyle(QNGameColor.inkFaint)
            Text(L("글을 하나 읽고 오면 숨은 글자를 찾을 수 있어요."))
                .font(QNFont.body(13).weight(.medium))
                .foregroundStyle(QNGameColor.ink)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - Actions

    private func tap(_ cellID: Int) {
        guard var updated = session else { return }
        let outcome = updated.tap(cellID)
        withAnimation(.easeOut(duration: 0.12)) {
            session = updated
        }
        guard case .wrong = outcome else {
            wrongIndex = nil
            return
        }
        wrongIndex = cellID
        if !reduceMotion {
            withAnimation(.easeInOut(duration: 0.08).repeatCount(1, autoreverses: true)) {
                shake = 3
            }
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(420))
            withAnimation(.easeOut(duration: 0.12)) {
                wrongIndex = nil
                shake = 0
                session?.clearWrong()
            }
        }
    }

    private func replay() {
        guard puzzles.indices.contains(index) else { return }
        withAnimation(.easeOut(duration: 0.18)) {
            session = HiddenFindSession(puzzle: puzzles[index])
            wrongIndex = nil
            shake = 0
        }
    }

    private func nextPuzzle() {
        guard !puzzles.isEmpty else { return }
        let next = puzzles.count == 1 ? 0 : (index + 1) % puzzles.count
        index = next
        withAnimation(.easeOut(duration: 0.18)) {
            session = HiddenFindSession(puzzle: puzzles[next])
            wrongIndex = nil
            shake = 0
        }
    }
}
