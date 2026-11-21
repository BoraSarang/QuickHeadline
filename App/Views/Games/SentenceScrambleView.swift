import SwiftUI
import QuickHeadlineCore

struct SentenceScrambleView: View {
    let puzzles: [SentencePuzzle]
    let onClose: () -> Void

    @State private var index: Int
    @State private var session: ScrambleSession?
    @State private var showHelp = false

    init(puzzles: [SentencePuzzle], onClose: @escaping () -> Void) {
        self.puzzles = puzzles
        self.onClose = onClose
        let start = puzzles.isEmpty ? 0 : Int.random(in: 0..<puzzles.count)
        _index = State(initialValue: start)
        _session = State(initialValue: puzzles.isEmpty ? nil : ScrambleSession(puzzle: puzzles[start]))
    }

    var body: some View {
        if let session {
            content(session)
        } else {
            emptyState
        }
    }

    private func content(_ session: ScrambleSession) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 8) {
                Text(L("읽던 문장을 원래 순서로 놓아 보세요."))
                    .font(QNFont.caption(12))
                    .foregroundStyle(QNColor.muted)
                Spacer()
                Text(L("%d개 조각", session.tokens.count))
                    .font(QNFont.caption(10.5))
                    .foregroundStyle(QNColor.faint)
            }

            targetArea(session)
            poolArea(session)

            if let first = session.tokens.first {
                Text(L("첫 조각 · %@…", String(first.prefix(1))))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
            }

            controls(session)

            if session.checked, session.isCorrect {
                completionCard(session)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else if session.checked {
                Text(L("조금 다르게 놓였어요. 다시 섞어 볼까요?"))
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNColor.muted)
            }

            if showHelp {
                helpPanel(session.puzzle)
                    .transition(.opacity)
            }

            Text(L("점수도 타이머도 없어요. 한 문장씩 천천히."))
                .font(QNFont.caption(10))
                .foregroundStyle(QNColor.faint)
        }
    }

    private func targetArea(_ session: ScrambleSession) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("내 문장"))
                .font(QNFont.caption(10.5).weight(.medium))
                .foregroundStyle(QNColor.faint)

            FlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                if session.placed.isEmpty {
                    Text(L("아래 조각을 탭해 문장을 만들어 보세요."))
                        .font(QNFont.caption(12))
                        .foregroundStyle(QNColor.faint)
                        .padding(.vertical, 14)
                }
                ForEach(session.placed) { tile in
                    Button {
                        returnTile(tile)
                    } label: {
                        tileLabel(tile, placed: true, language: session.puzzle.language)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(L("탭하면 조각이 아래로 돌아가요."))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 64, alignment: .topLeading)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .fill(QNColor.surface)
        )
        .overlay(
            RoundedRectangle(cornerRadius: QN.rLG, style: .continuous)
                .strokeBorder(
                    targetBorder(session),
                    style: StrokeStyle(
                        lineWidth: 1,
                        dash: session.checked && !session.isCorrect ? [5, 4] : []
                    )
                )
        )
    }

    private func poolArea(_ session: ScrambleSession) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("조각"))
                .font(QNFont.caption(10.5).weight(.medium))
                .foregroundStyle(QNColor.faint)

            FlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                ForEach(session.pool) { tile in
                    Button {
                        take(tile)
                    } label: {
                        tileLabel(tile, placed: false, language: session.puzzle.language)
                    }
                    .buttonStyle(.plain)
                    .disabled(session.checked)
                }
                if session.pool.isEmpty {
                    Text(L("모든 조각을 올렸어요."))
                        .font(QNFont.caption(11))
                        .foregroundStyle(QNColor.faint)
                        .padding(.vertical, 8)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        }
    }

    private func tileLabel(_ tile: ScrambleTile, placed: Bool, language: ContentLanguage) -> some View {
        Text(tile.text)
            .font(language == .japanese ? .system(size: 18, weight: .medium) : .system(size: 16, weight: .medium))
            .foregroundStyle(placed ? QNColor.text : QNColor.textSoft)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                    .fill(placed ? QNColor.surface2 : QNColor.surface)
            )
            .overlay(
                RoundedRectangle(cornerRadius: QN.rSM, style: .continuous)
                    .strokeBorder(placed ? QNColor.line : QNColor.lineStrong, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: QN.rSM, style: .continuous))
    }

    private func controls(_ session: ScrambleSession) -> some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(.easeOut(duration: 0.14)) { showHelp.toggle() }
            } label: {
                HStack(spacing: 5) {
                    Image(systemName: "text.magnifyingglass")
                        .font(.system(size: 10, weight: .medium))
                    Text(showHelp ? L("도움 접기") : L("도움 보기"))
                }
            }
            .buttonStyle(QNSecondaryButtonStyle())

            Spacer()

            if session.checked, !session.isCorrect {
                Button(L("다시 섞기")) { reshuffle() }
                    .buttonStyle(QNPrimaryButtonStyle())
            } else {
                Button(L("확인")) { check() }
                    .buttonStyle(QNPrimaryButtonStyle())
                    .disabled(!session.isComplete || session.checked)
            }
        }
    }

    private func completionCard(_ session: ScrambleSession) -> some View {
        QNCard(padding: 16) {
            VStack(alignment: .leading, spacing: 10) {
                Text(L("원래 문장이에요"))
                    .font(QNFont.title(17))
                    .foregroundStyle(QNColor.text)
                Text(session.puzzle.text)
                    .font(session.puzzle.language == .japanese
                        ? .system(size: 17, weight: .medium)
                        : .system(size: 15, weight: .regular))
                    .foregroundStyle(QNColor.text)
                    .fixedSize(horizontal: false, vertical: true)
                if !session.puzzle.reading.isEmpty {
                    Text(session.puzzle.reading)
                        .font(QNFont.pron(12))
                        .foregroundStyle(QNColor.jade)
                }
                if !session.puzzle.meaning.isEmpty {
                    Text(session.puzzle.meaning)
                        .font(QNFont.meaning(12.5))
                        .foregroundStyle(QNColor.textSoft)
                }
                HStack(spacing: 8) {
                    Button(L("다음 문장")) { nextPuzzle() }
                        .buttonStyle(QNPrimaryButtonStyle())
                    Button(L("한 번 더")) { reshuffle() }
                        .buttonStyle(QNSecondaryButtonStyle())
                    Button(L("도감으로")) { onClose() }
                        .buttonStyle(QNSecondaryButtonStyle())
                    Spacer()
                }
            }
        }
    }

    private func helpPanel(_ puzzle: SentencePuzzle) -> some View {
        QNCard(padding: 14) {
            VStack(alignment: .leading, spacing: 7) {
                if !puzzle.reading.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(L("발음"))
                            .font(QNFont.caption(10).weight(.medium))
                            .foregroundStyle(QNColor.faint)
                            .frame(width: 34, alignment: .leading)
                        Text(puzzle.reading)
                            .font(QNFont.pron(12))
                            .foregroundStyle(QNColor.jade)
                    }
                }
                if !puzzle.meaning.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(L("뜻"))
                            .font(QNFont.caption(10).weight(.medium))
                            .foregroundStyle(QNColor.faint)
                            .frame(width: 34, alignment: .leading)
                        Text(puzzle.meaning)
                            .font(QNFont.meaning(12.5))
                            .foregroundStyle(QNColor.textSoft)
                    }
                }
                if puzzle.reading.isEmpty, puzzle.meaning.isEmpty {
                    Text(L("이 문장의 도움말은 아직 없어요."))
                        .font(QNFont.caption(11))
                        .foregroundStyle(QNColor.muted)
                }
                Text(L("「%@」에서 읽은 문장이에요.", puzzle.articleTitle))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNColor.faint)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "text.badge.plus")
                .font(.system(size: 22))
                .foregroundStyle(QNColor.faint)
            Text(L("글을 하나 읽고 오면 문장 조각을 만들 수 있어요."))
                .font(QNFont.body(13).weight(.medium))
                .foregroundStyle(QNColor.text)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - Actions

    private func take(_ tile: ScrambleTile) {
        session?.take(tile.id)
    }

    private func returnTile(_ tile: ScrambleTile) {
        session?.returnTile(tile.id)
    }

    private func check() {
        withAnimation(.easeOut(duration: 0.16)) {
            _ = session?.check()
        }
    }

    private func reshuffle() {
        withAnimation(.easeOut(duration: 0.18)) {
            session?.reshuffle()
            showHelp = false
        }
    }

    private func nextPuzzle() {
        guard !puzzles.isEmpty else { return }
        let next = puzzles.count == 1 ? 0 : (index + 1) % puzzles.count
        index = next
        withAnimation(.easeOut(duration: 0.18)) {
            session = ScrambleSession(puzzle: puzzles[next])
            showHelp = false
        }
    }

    private func targetBorder(_ session: ScrambleSession) -> Color {
        if session.checked, session.isCorrect { return QNColor.jade }
        if session.checked { return QNColor.lineStrong }
        return QNColor.line
    }
}
