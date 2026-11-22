import SwiftUI
import QuickHeadlineCore

struct SentenceScrambleView: View {
    let puzzles: [SentencePuzzle]
    let variants: Bool
    /// Curated boards finish after this many sentences. Free play passes `nil`
    /// and every solved sentence is a finished round.
    let goal: Int?
    let onClose: () -> Void
    let onFinish: () -> Void

    @State private var index: Int
    @State private var session: ScrambleSession?
    @State private var showHelp = false
    @State private var solvedIDs: Set<UUID> = []
    @State private var solvedCount = 0

    init(
        puzzles: [SentencePuzzle],
        variants: Bool = false,
        goal: Int? = nil,
        onClose: @escaping () -> Void,
        onFinish: @escaping () -> Void = {}
    ) {
        self.puzzles = puzzles
        self.variants = variants
        self.goal = goal
        self.onClose = onClose
        self.onFinish = onFinish
        let start = puzzles.isEmpty ? 0 : Int.random(in: 0..<puzzles.count)
        _index = State(initialValue: start)
        _session = State(
            initialValue: puzzles.isEmpty
                ? nil
                : Self.makeSession(puzzles[start], variants: variants)
        )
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
                Text(variants
                    ? L("조각을 놓아 자연스러운 문장을 만들어 보세요. 순서가 여러 가지일 수 있어요.")
                    : L("읽던 문장을 원래 순서로 놓아 보세요."))
                    .font(QNFont.caption(12))
                    .foregroundStyle(QNGameColor.inkMuted)
                Spacer()
                if let goal {
                    Text(L("%d / %d", min(solvedCount + 1, goal), goal))
                        .font(QNFont.caption(10).weight(.medium))
                        .foregroundStyle(QNGameColor.inkSoft)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Capsule().fill(QNGameColor.paperShade))
                }
                Text(L("%d개 조각", session.tokens.count))
                    .font(QNFont.caption(10).weight(.medium))
                    .foregroundStyle(QNGameColor.inkSoft)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(QNGameColor.paperShade))
            }

            targetArea(session)
            poolArea(session)

            if let first = session.tokens.first {
                Text(L("첫 조각 · %@…", String(first.prefix(1))))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNGameColor.inkMuted)
            }

            controls(session)

            if session.checked, session.isCorrect {
                completionCard(session)
                    .transition(.opacity.combined(with: .move(edge: .bottom)))
            } else if session.checked {
                Text(variants
                    ? L("조금 다른 순서예요. 도움을 보고 다시 놓아 보세요.")
                    : L("조금 다르게 놓였어요. 다시 섞어 볼까요?"))
                    .font(QNFont.caption(11.5))
                    .foregroundStyle(QNGameColor.inkMuted)
            }

            if showHelp {
                helpPanel(session.puzzle)
                    .transition(.opacity)
            }
        }
    }

    private func targetArea(_ session: ScrambleSession) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(L("내 문장"))
                .font(QNFont.caption(10.5).weight(.medium))
                .foregroundStyle(QNGameColor.inkMuted)

            FlowLayout(horizontalSpacing: 6, verticalSpacing: 6) {
                if session.placed.isEmpty {
                    Text(L("아래 조각을 탭해 문장을 만들어 보세요."))
                        .font(QNFont.caption(12))
                        .foregroundStyle(QNGameColor.inkMuted)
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
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(QNGameColor.card.opacity(0.62))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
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
                .foregroundStyle(QNGameColor.inkMuted)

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
                        .foregroundStyle(QNGameColor.inkMuted)
                        .padding(.vertical, 8)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 44, alignment: .topLeading)
        }
    }

    private func tileLabel(_ tile: ScrambleTile, placed: Bool, language: ContentLanguage) -> some View {
        Text(tile.text)
            .font(language == .japanese ? .system(size: 18, weight: .medium) : .system(size: 16, weight: .medium))
            .foregroundStyle(placed ? QNGameColor.ink : QNGameColor.inkSoft)
            .lineLimit(1)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(placed ? QNGameColor.paperShade : QNGameColor.card)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(placed ? QNGameColor.paperLine : QNGameColor.inkFaint.opacity(0.45), lineWidth: 1)
            )
            .shadow(color: .black.opacity(placed ? 0 : 0.06), radius: 1.5, y: 1)
            .contentShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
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
            .buttonStyle(QNGameSecondaryButtonStyle())

            Spacer()

            if session.checked, !session.isCorrect {
                Button(L("다시 섞기")) { reshuffle() }
                    .buttonStyle(QNGamePrimaryButtonStyle())
            } else {
                Button(L("확인")) { check() }
                    .buttonStyle(QNGamePrimaryButtonStyle())
                    .disabled(!session.isComplete || session.checked)
            }
        }
    }

    private func completionCard(_ session: ScrambleSession) -> some View {
        QNGameCard(padding: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(alignment: .top, spacing: 12) {
                    Text(variants ? L("자연스러운 문장이에요") : L("원래 문장이에요"))
                        .font(.system(size: 18, weight: .bold, design: .serif))
                        .foregroundStyle(QNGameColor.ink)
                    Spacer(minLength: 8)
                    HankoStamp(text: "見事", size: 44)
                }
                Text(variants ? session.placedText : session.puzzle.text)
                    .font(session.puzzle.language == .japanese
                        ? .system(size: 17, weight: .medium)
                        : .system(size: 15, weight: .regular))
                    .foregroundStyle(QNGameColor.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if variants, session.placedText != session.originalText {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(L("원래 문장"))
                            .font(QNFont.caption(10).weight(.medium))
                            .foregroundStyle(QNGameColor.inkMuted)
                        Text(session.puzzle.text)
                            .font(session.puzzle.language == .japanese
                                ? .system(size: 15, weight: .medium)
                                : .system(size: 13.5, weight: .regular))
                            .foregroundStyle(QNGameColor.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if !session.puzzle.reading.isEmpty {
                    Text(session.puzzle.reading)
                        .font(QNFont.pron(12))
                        .foregroundStyle(QNGameColor.jade)
                }
                if !session.puzzle.meaning.isEmpty {
                    Text(session.puzzle.meaning)
                        .font(QNFont.meaning(12.5))
                        .foregroundStyle(QNGameColor.inkSoft)
                }
                HStack(spacing: 8) {
                    if !reachedGoal {
                        Button(L("다음 문장")) { nextPuzzle() }
                            .buttonStyle(QNGamePrimaryButtonStyle())
                    }
                    Button(L("한 번 더")) { reshuffle() }
                        .buttonStyle(QNGameSecondaryButtonStyle())
                    Button(L("한 판으로")) { onClose() }
                        .buttonStyle(QNGameSecondaryButtonStyle())
                    Spacer()
                }
            }
        }
    }

    private func helpPanel(_ puzzle: SentencePuzzle) -> some View {
        QNGameCard(padding: 14) {
            VStack(alignment: .leading, spacing: 7) {
                if !puzzle.reading.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(L("발음"))
                            .font(QNFont.caption(10).weight(.medium))
                            .foregroundStyle(QNGameColor.inkMuted)
                            .frame(width: 34, alignment: .leading)
                        Text(puzzle.reading)
                            .font(QNFont.pron(12))
                            .foregroundStyle(QNGameColor.jade)
                    }
                }
                if !puzzle.meaning.isEmpty {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(L("뜻"))
                            .font(QNFont.caption(10).weight(.medium))
                            .foregroundStyle(QNGameColor.inkMuted)
                            .frame(width: 34, alignment: .leading)
                        Text(puzzle.meaning)
                            .font(QNFont.meaning(12.5))
                            .foregroundStyle(QNGameColor.inkSoft)
                    }
                }
                if puzzle.reading.isEmpty, puzzle.meaning.isEmpty {
                    Text(L("이 문장의 도움말은 아직 없어요."))
                        .font(QNFont.caption(11))
                        .foregroundStyle(QNGameColor.inkMuted)
                }
                Text(L("「%@」에서 읽은 문장이에요.", puzzle.articleTitle))
                    .font(QNFont.caption(10))
                    .foregroundStyle(QNGameColor.inkMuted)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "text.badge.plus")
                .font(.system(size: 22))
                .foregroundStyle(QNGameColor.inkFaint)
            Text(L("글을 하나 읽고 오면 문장 조각을 만들 수 있어요."))
                .font(QNFont.body(13).weight(.medium))
                .foregroundStyle(QNGameColor.ink)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 40)
    }

    // MARK: - Actions

    private static func makeSession(
        _ puzzle: SentencePuzzle,
        variants: Bool
    ) -> ScrambleSession {
        let accepted = variants
            ? SentenceVariants.acceptedOrders(tokens: puzzle.tokens, language: puzzle.language)
            : nil
        return ScrambleSession(puzzle: puzzle, acceptedOrders: accepted)
    }

    private func take(_ tile: ScrambleTile) {
        session?.take(tile.id)
    }

    private func returnTile(_ tile: ScrambleTile) {
        session?.returnTile(tile.id)
    }

    private var reachedGoal: Bool {
        guard let goal else { return false }
        return solvedCount >= goal
    }

    private func check() {
        let solved = session?.check() ?? false
        guard solved else { return }
        if let id = session?.puzzle.sentenceID, solvedIDs.insert(id).inserted {
            withAnimation(.easeOut(duration: 0.16)) {
                solvedCount = solvedIDs.count
            }
        }
        if goal == nil || solvedCount >= (goal ?? 0) {
            onFinish()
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
            session = Self.makeSession(puzzles[next], variants: variants)
            showHelp = false
        }
    }

    private func targetBorder(_ session: ScrambleSession) -> Color {
        if session.checked, session.isCorrect { return QNGameColor.jade }
        if session.checked { return QNGameColor.vermilion.opacity(0.7) }
        return QNGameColor.paperLine
    }
}
